import 'package:sqflite/sqflite.dart';

import '../domain/settings.dart';

class SettingsRepository {
  SettingsRepository(this._db);

  final Database _db;

  Future<AppSettings> load() async => AppSettings.fromMap({
    for (final row in await _db.query('settings'))
      row['key']! as String: row['value']! as String,
  });

  Future<void> save(AppSettings settings) async {
    final batch = _db.batch();
    settings.toMap().forEach((key, value) {
      batch.insert('settings', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    await batch.commit(noResult: true);
  }
}
