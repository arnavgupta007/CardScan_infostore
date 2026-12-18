import 'package:card_scan/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home screen shows the scan action', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: CardScanApp()));

    expect(find.text('CardScan'), findsOneWidget);
    expect(find.text('Scan Card'), findsOneWidget);
  });
}
