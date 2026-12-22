import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

typedef Migration = Future<void> Function(DatabaseExecutor db);

/// Opens the single SQLite file shared by the Flutter UI and the native
/// notification and widget code.
///
/// The native side (`AmdaitStore.kt`) reads the same tables. Any schema change
/// needs a migration here, a bump of [schemaVersion] and a matching update of
/// `AmdaitStore.SCHEMA_VERSION`.
abstract final class AppDatabase {
  static const String fileName = 'amdait.db';
  static const int schemaVersion = 2;

  /// Steps keyed by the version they upgrade to.
  static const Map<int, Migration> migrations = {
    1: _createInitialSchema,
    2: _addDayWindow,
  };

  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final databases = factory ?? databaseFactory;
    return databases.openDatabase(
      path ?? p.join(await databases.getDatabasesPath(), fileName),
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => migrate(db, from: 0, to: version),
        onUpgrade: (db, from, to) => migrate(db, from: from, to: to),
      ),
    );
  }

  static Future<void> migrate(
    DatabaseExecutor db, {
    required int from,
    required int to,
    Map<int, Migration> steps = migrations,
  }) async {
    for (var version = from + 1; version <= to; version++) {
      final step = steps[version];
      if (step == null) {
        throw StateError('Missing database migration to version $version');
      }
      await step(db);
    }
  }

  static Future<void> _createInitialSchema(DatabaseExecutor db) async {
    // Columns ending in _day hold days since 1970-01-01, columns ending in _at
    // hold milliseconds since the epoch, *_minutes hold minutes after midnight.
    await db.execute('''
      CREATE TABLE tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL
          CHECK (kind IN ('essential', 'flexible', 'oneTime', 'goal')),
        title TEXT NOT NULL,
        icon TEXT,
        notes TEXT NOT NULL DEFAULT '',
        position INTEGER NOT NULL DEFAULT 0,
        start_day INTEGER,
        due_day INTEGER,
        reminder_days_before INTEGER,
        reminder_minutes INTEGER,
        show_streak INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        completed_at INTEGER,
        archived_at INTEGER,
        deleted_at INTEGER
      )''');
    await db.execute('''
      CREATE TABLE schedule_revisions (
        task_id INTEGER NOT NULL REFERENCES tasks (id) ON DELETE CASCADE,
        effective_day INTEGER NOT NULL,
        weekdays INTEGER NOT NULL,
        end_day INTEGER,
        PRIMARY KEY (task_id, effective_day)
      )''');
    await db.execute('''
      CREATE TABLE pauses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        task_id INTEGER NOT NULL REFERENCES tasks (id) ON DELETE CASCADE,
        start_day INTEGER NOT NULL,
        end_day INTEGER
      )''');
    await db.execute('CREATE INDEX pauses_by_task ON pauses (task_id)');
    // The primary key is what guarantees at most one completion a day, no
    // matter whether the app, the widget or a notification records it.
    await db.execute('''
      CREATE TABLE completions (
        task_id INTEGER NOT NULL REFERENCES tasks (id) ON DELETE CASCADE,
        day INTEGER NOT NULL,
        completed_at INTEGER NOT NULL,
        PRIMARY KEY (task_id, day)
      )''');
    await db.execute('''
      CREATE TABLE subtasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        task_id INTEGER NOT NULL REFERENCES tasks (id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        position INTEGER NOT NULL DEFAULT 0,
        is_done INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER
      )''');
    await db.execute('CREATE INDEX subtasks_by_task ON subtasks (task_id)');
    await db.execute('''
      CREATE TABLE subtask_completions (
        subtask_id INTEGER NOT NULL REFERENCES subtasks (id) ON DELETE CASCADE,
        day INTEGER NOT NULL,
        PRIMARY KEY (subtask_id, day)
      )''');
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )''');
  }

  /// Minutes after midnight; null means the start or the end of the day.
  static Future<void> _addDayWindow(DatabaseExecutor db) async {
    await db.execute('ALTER TABLE tasks ADD COLUMN window_start INTEGER');
    await db.execute('ALTER TABLE tasks ADD COLUMN window_end INTEGER');
  }
}
