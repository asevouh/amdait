import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/day_window.dart';
import '../domain/task.dart';
import '../domain/weekdays.dart';
import 'app_database.dart';

enum BackupError {
  /// Not JSON, or not a backup of this app.
  notABackup,

  /// The content does not match its checksum or breaks the data rules.
  corrupted,

  /// Written by a newer version of the app.
  tooNew,
}

class BackupException implements Exception {
  const BackupException(this.error, [this.detail = '']);

  final BackupError error;
  final String detail;

  @override
  String toString() => 'BackupException(${error.name}: $detail)';
}

/// A validated backup that is ready to be restored.
class Backup {
  const Backup._(this.exportedAt, this._tables);

  final DateTime exportedAt;
  final Map<String, List<Map<String, Object?>>> _tables;

  int get taskCount => _tables['tasks']!.length;
}

class BackupService {
  BackupService(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const String _format = 'amdait-backup';

  /// Tables in dependency order. A trailing `?` marks a nullable column.
  static const Map<String, Map<String, String>> _schema = {
    'tasks': {
      'id': 'int',
      'kind': 'text',
      'title': 'text',
      'icon': 'text?',
      'notes': 'text',
      'position': 'int',
      'start_day': 'int?',
      'due_day': 'int?',
      'reminder_days_before': 'int?',
      'reminder_minutes': 'int?',
      'show_streak': 'int',
      // Missing in backups of schema version 1, which reads as null.
      'window_start': 'int?',
      'window_end': 'int?',
      'created_at': 'int',
      'updated_at': 'int',
      'completed_at': 'int?',
      'archived_at': 'int?',
    },
    'schedule_revisions': {
      'task_id': 'int',
      'effective_day': 'int',
      'weekdays': 'int',
      'end_day': 'int?',
    },
    'pauses': {
      'id': 'int',
      'task_id': 'int',
      'start_day': 'int',
      'end_day': 'int?',
    },
    'completions': {'task_id': 'int', 'day': 'int', 'completed_at': 'int'},
    'subtasks': {
      'id': 'int',
      'task_id': 'int',
      'title': 'text',
      'position': 'int',
      'is_done': 'int',
      'deleted_at': 'int?',
    },
    'subtask_completions': {'subtask_id': 'int', 'day': 'int'},
    'settings': {'key': 'text', 'value': 'text'},
  };

  final Database _db;
  final DateTime Function() _clock;

  Future<String> export() async {
    final data = await _db.transaction((txn) async {
      const liveTask = 'SELECT id FROM tasks WHERE deleted_at IS NULL';
      const filters = {
        'tasks': 'deleted_at IS NULL',
        'schedule_revisions': 'task_id IN ($liveTask)',
        'pauses': 'task_id IN ($liveTask)',
        'completions': 'task_id IN ($liveTask)',
        'subtasks': 'task_id IN ($liveTask)',
        'subtask_completions':
            'subtask_id IN (SELECT id FROM subtasks WHERE task_id IN ($liveTask))',
      };
      return {
        for (final MapEntry(key: table, value: columns) in _schema.entries)
          table: await txn.query(
            table,
            columns: [...columns.keys],
            where: filters[table],
          ),
      };
    });
    return jsonEncode({
      'format': _format,
      'schemaVersion': AppDatabase.schemaVersion,
      'exportedAt': _clock().toUtc().toIso8601String(),
      'checksum': _checksum(jsonEncode(data)),
      'data': data,
    });
  }

  /// Checks [source] completely without touching the database.
  static Backup parse(String source) {
    final Object? root;
    try {
      root = jsonDecode(source);
    } on FormatException catch (e) {
      throw BackupException(BackupError.notABackup, e.message);
    }
    if (root is! Map<String, Object?> || root['format'] != _format) {
      throw const BackupException(BackupError.notABackup);
    }
    final version = root['schemaVersion'];
    if (version is! int || version < 1) _corrupted('schemaVersion');
    if (version > AppDatabase.schemaVersion) {
      throw const BackupException(BackupError.tooNew);
    }
    final data = root['data'];
    if (data is! Map<String, Object?>) _corrupted('data');
    if (root['checksum'] != _checksum(jsonEncode(data))) {
      _corrupted('checksum');
    }
    final exportedAt = DateTime.tryParse('${root['exportedAt']}');
    if (exportedAt == null) _corrupted('exportedAt');

    final tables = {
      for (final MapEntry(key: table, value: columns) in _schema.entries)
        table: _readRows(table, columns, data[table]),
    };
    _checkRules(tables);
    return Backup._(exportedAt, tables);
  }

  /// Replaces all current data. Rolls back completely if anything fails.
  Future<void> restore(Backup backup) async {
    try {
      await _db.transaction((txn) async {
        for (final table in _schema.keys.toList().reversed) {
          await txn.delete(table);
        }
        final batch = txn.batch();
        backup._tables.forEach((table, rows) {
          for (final row in rows) {
            batch.insert(table, row);
          }
        });
        await batch.commit(noResult: true);
      });
    } on DatabaseException catch (e) {
      // Duplicate keys and dangling references are rejected by the schema.
      throw BackupException(BackupError.corrupted, '$e');
    }
  }

  static Never _corrupted(String detail) =>
      throw BackupException(BackupError.corrupted, detail);

  static List<Map<String, Object?>> _readRows(
    String table,
    Map<String, String> columns,
    Object? rows,
  ) {
    if (rows is! List<Object?>) _corrupted(table);
    return [
      for (final row in rows)
        if (row is! Map<String, Object?>)
          _corrupted(table)
        else
          {
            for (final MapEntry(key: column, value: type) in columns.entries)
              column: _readValue('$table.$column', type, row[column]),
          },
    ];
  }

  static Object? _readValue(String path, String type, Object? value) {
    if (value == null) return type.endsWith('?') ? null : _corrupted(path);
    final valid = type.startsWith('int') ? value is int : value is String;
    return valid ? value : _corrupted(path);
  }

  static void _checkRules(Map<String, List<Map<String, Object?>>> tables) {
    final scheduled = {
      for (final row in tables['schedule_revisions']!) row['task_id'],
    };
    for (final row in tables['tasks']!) {
      final kind = TaskKind.values.asNameMap()[row['kind']];
      if (kind == null) _corrupted('tasks.kind');
      if ((row['title']! as String).trim().isEmpty) _corrupted('tasks.title');
      final startDay = row['start_day'] as int?;
      final dueDay = row['due_day'] as int?;
      if (kind.isDaily &&
          (startDay == null || !scheduled.contains(row['id']))) {
        _corrupted('tasks.start_day');
      }
      if (startDay != null && dueDay != null && dueDay < startDay) {
        _corrupted('tasks.due_day');
      }
      final window = DayWindow(
        start: row['window_start'] as int?,
        end: row['window_end'] as int?,
      );
      if (!window.isValid ||
          window.start < 0 ||
          window.end > DayWindow.lastMinute) {
        _corrupted('tasks.window');
      }
    }
    for (final row in tables['schedule_revisions']!) {
      final weekdays = row['weekdays']! as int;
      if (weekdays < 1 || weekdays > Weekdays.everyDayMask) {
        _corrupted('schedule_revisions.weekdays');
      }
    }
  }

  /// CRC-32 of the UTF-8 bytes, enough to notice accidental damage.
  static int _checksum(String text) {
    var crc = 0xFFFFFFFF;
    for (final byte in utf8.encode(text)) {
      crc ^= byte;
      for (var bit = 0; bit < 8; bit++) {
        crc = crc.isOdd ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
      }
    }
    return crc ^ 0xFFFFFFFF;
  }
}
