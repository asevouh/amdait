import 'package:amdait/data/app_database.dart';
import 'package:amdait/data/settings_repository.dart';
import 'package:amdait/data/task_repository.dart';
import 'package:amdait/domain/day.dart';
import 'package:amdait/domain/day_window.dart';
import 'package:amdait/domain/settings.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/database.dart';

void main() {
  Future<Database> open(String path) =>
      AppDatabase.open(factory: databaseFactoryFfi, path: path);

  test('creates an empty schema at the current version', () async {
    final db = await openMemoryDatabase();
    expect(await db.getVersion(), AppDatabase.schemaVersion);
    for (final table in tableNames) {
      expect(await db.query(table), isEmpty, reason: table);
    }
    expect((await db.rawQuery('PRAGMA foreign_keys')).single.values.single, 1);
  });

  test('keeps data and settings across close and reopen', () async {
    final path = await temporaryDatabasePath();
    var db = await open(path);
    final id = await TaskRepository(
      db,
    ).create(const TaskDraft(kind: TaskKind.essential, title: 'Persisted'));
    final today = Day.fromDateTime(DateTime.now());
    await TaskRepository(db).setDone(id, day: today, done: true);
    await SettingsRepository(
      db,
    ).save(const AppSettings(firstWeekday: DateTime.monday));
    await db.close();

    db = await open(path);
    addTearDown(db.close);
    final tasks = await TaskRepository(db).loadTasks(today: today);
    expect(tasks.single.title, 'Persisted');
    expect(await TaskRepository(db).loadCompletions(), {
      id: {today.epoch},
    });
    final settings = await SettingsRepository(db).load();
    expect(settings.firstWeekday, DateTime.monday);
  });

  test('saving settings again replaces them', () async {
    final repository = SettingsRepository(await openMemoryDatabase());
    await repository.save(const AppSettings(showQuotes: false));
    await repository.save(const AppSettings(dueMinutes: 30));
    final settings = await repository.load();
    expect((settings.showQuotes, settings.dueMinutes), (true, 30));
  });

  test('migrate runs the missing steps in order', () async {
    final db = await openMemoryDatabase();
    final ran = <int>[];
    await AppDatabase.migrate(
      db,
      from: 1,
      to: 4,
      steps: {
        for (final version in [4, 2, 1, 3])
          version: (_) async => ran.add(version),
      },
    );
    expect(ran, [2, 3, 4]);
  });

  test('migrate fails on a missing step', () async {
    final db = await openMemoryDatabase();
    await expectLater(
      AppDatabase.migrate(db, from: 1, to: 3, steps: {2: (_) async {}}),
      throwsStateError,
    );
  });

  test('an upgrade to the next version preserves the rows', () async {
    final path = await temporaryDatabasePath();
    var db = await open(path);
    await TaskRepository(db).create(
      const TaskDraft(
        kind: TaskKind.essential,
        title: 'Old',
        subtasks: [SubtaskDraft(title: 'Step')],
      ),
    );
    final before = await dump(db);
    await db.close();

    db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: AppDatabase.schemaVersion + 1,
        onUpgrade: (db, from, to) => AppDatabase.migrate(
          db,
          from: from,
          to: to,
          steps: {
            AppDatabase.schemaVersion + 1: (db) =>
                db.execute('ALTER TABLE tasks ADD COLUMN extra TEXT'),
          },
        ),
      ),
    );
    addTearDown(db.close);
    expect(await db.getVersion(), AppDatabase.schemaVersion + 1);
    final after = await dump(db);
    expect(after['tasks'], [
      for (final row in before['tasks']!) {...row, 'extra': null},
    ]);
    expect(after['subtasks'], before['subtasks']);
    expect(after['schedule_revisions'], before['schedule_revisions']);
  });

  test(
    'upgrading from version 1 keeps tasks and gives them the whole day',
    () async {
      final path = await temporaryDatabasePath();
      final old = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => AppDatabase.migrate(db, from: 0, to: 1),
        ),
      );
      final id = await old.insert('tasks', {
        'kind': 'essential',
        'title': 'Old',
        'start_day': 20000,
        'created_at': 1,
        'updated_at': 1,
      });
      await old.insert('schedule_revisions', {
        'task_id': id,
        'effective_day': 20000,
        'weekdays': 127,
      });
      await old.insert('completions', {
        'task_id': id,
        'day': 20001,
        'completed_at': 1,
      });
      await old.close();

      final db = await open(path);
      addTearDown(db.close);
      expect(await db.getVersion(), 2);
      final task = (await TaskRepository(
        db,
      ).loadTasks(today: const Day(20002))).single;
      expect((task.title, task.window), ('Old', const DayWindow()));
      expect(await TaskRepository(db).loadCompletions(), {
        id: {20001},
      });
    },
  );
}
