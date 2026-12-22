import 'dart:io';

import 'package:amdait/data/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Every table of the schema.
const List<String> tableNames = [
  'tasks',
  'schedule_revisions',
  'pauses',
  'completions',
  'subtasks',
  'subtask_completions',
  'settings',
];

/// Opens a private in-memory database that is closed after the test.
Future<Database> openMemoryDatabase() async {
  sqfliteFfiInit();
  final db = await AppDatabase.open(
    factory: databaseFactoryFfi,
    path: inMemoryDatabasePath,
  );
  addTearDown(db.close);
  return db;
}

/// A database path in a fresh directory that is removed after the test.
/// Register it before opening, so connections are closed first.
Future<String> temporaryDatabasePath() async {
  sqfliteFfiInit();
  final directory = await Directory.systemTemp.createTemp('amdait_test_');
  addTearDown(() => directory.delete(recursive: true));
  return p.join(directory.path, 'test.db');
}

/// The complete content of the database, in a stable order.
Future<Map<String, List<Map<String, Object?>>>> dump(Database db) async => {
  for (final table in tableNames) table: await db.query(table, orderBy: '1, 2'),
};
