import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'history_providers.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(savedCardsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Saved cards')),
      body: cards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Saved cards could not be loaded.'),
              TextButton(
                onPressed: () => ref.invalidate(savedCardsProvider),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
        data: (items) => items.isEmpty
            ? const Center(child: Text('No saved cards yet.'))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final saved = items[index];
                  final card = saved.card;
                  final title = card.name.trim().isNotEmpty
                      ? card.name
                      : card.company;
                  final details = [
                    card.designation,
                    card.company,
                  ].where((value) => value.trim().isNotEmpty).join(' · ');
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.badge_outlined),
                      ),
                      title: Text(title.isEmpty ? 'Business card' : title),
                      subtitle: Text(
                        [
                          if (details.isNotEmpty) details,
                          if (card.phone.isNotEmpty) card.phone,
                          if (card.email.isNotEmpty) card.email,
                          DateFormat.yMMMd().format(card.scannedAt),
                        ].join('\n'),
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: 'Delete card',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Delete this card?'),
                              content: const Text(
                                'This removes it from this device.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true) {
                            await ref
                                .read(savedCardsProvider.notifier)
                                .delete(saved.id);
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
