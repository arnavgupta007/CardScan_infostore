import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/business_card.dart';

class SavedCard {
  const SavedCard({required this.id, required this.card});

  final int id;
  final BusinessCard card;
}

/// Local SQLite storage for reviewed business cards.
class LocalDb {
  LocalDb._();

  static final LocalDb instance = LocalDb._();
  Future<Database>? _database;

  Future<Database> get database => _database ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final directory = await getApplicationDocumentsDirectory();
    return openDatabase(
      path.join(directory.path, 'cardscan.db'),
      version: 1,
      onCreate: (db, version) => db.execute('''
        CREATE TABLE cards (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          designation TEXT NOT NULL,
          company TEXT NOT NULL,
          phone TEXT NOT NULL,
          email TEXT NOT NULL,
          website TEXT NOT NULL,
          address TEXT NOT NULL,
          notes TEXT NOT NULL,
          scannedAt TEXT NOT NULL
        )
      '''),
    );
  }

  Future<int> insert(BusinessCard card) async {
    final db = await database;
    return db.insert('cards', card.toJson());
  }

  Future<List<SavedCard>> getAll() async {
    final db = await database;
    final rows = await db.query('cards', orderBy: 'scannedAt DESC, id DESC');
    return rows
        .map((row) {
          final values = Map<String, dynamic>.from(row);
          final id = values.remove('id') as int;
          return SavedCard(id: id, card: BusinessCard.fromJson(values));
        })
        .toList(growable: false);
  }

  Future<int> update(int id, BusinessCard card) async {
    final db = await database;
    return db.update('cards', card.toJson(), where: 'id = ?', whereArgs: [id]);
  }

  Future<int> delete(int id) async {
    final db = await database;
    return db.delete('cards', where: 'id = ?', whereArgs: [id]);
  }
}
