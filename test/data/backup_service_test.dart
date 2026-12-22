import 'dart:convert';

import 'package:amdait/data/app_database.dart';
import 'package:amdait/data/backup_service.dart';
import 'package:amdait/data/settings_repository.dart';
import 'package:amdait/data/task_repository.dart';
import 'package:amdait/domain/day_window.dart';
import 'package:amdait/domain/settings.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/backup_tools.dart';
import '../support/builders.dart';
import '../support/database.dart';
import '../support/fake_clock.dart';

/// Fills every table, using Arabic sample content.
Future<void> seed(Database db, FakeClock clock) async {
  final tasks = TaskRepository(db, clock: clock.call);
  final daily = await tasks.create(
    const TaskDraft(
      kind: TaskKind.essential,
      title: 'قراءة وِرد اليوم',
      notes: 'سطر أول\n"اقتباس" \\ 📖',
      subtasks: [
        SubtaskDraft(title: 'صفحة'),
        SubtaskDraft(title: 'مراجعة'),
      ],
    ),
  );
  await tasks.create(
    TaskDraft(
      kind: TaskKind.oneTime,
      title: 'تسليم التقرير',
      startDay: monday,
      dueDay: monday + 3,
      reminderDaysBefore: 1,
      reminderMinutes: 480,
    ),
  );
  final goal = await tasks.create(
    const TaskDraft(
      kind: TaskKind.goal,
      title: 'تعلم لغة',
      subtasks: [SubtaskDraft(title: 'المرحلة الأولى')],
    ),
  );
  await tasks.setDone(daily, day: monday, done: true);
  await tasks.setPracticed(goal, day: monday, practiced: true);
  await tasks.setPaused(daily, true);
  await SettingsRepository(
    db,
  ).save(const AppSettings(notificationMode: NotificationMode.silent));
}

void main() {
  late Database source;
  late Database target;
  late FakeClock clock;
  late String backup;

  setUp(() async {
    source = await openMemoryDatabase();
    target = await openMemoryDatabase();
    clock = FakeClock(monday);
    await seed(source, clock);
    backup = await BackupService(source, clock: clock.call).export();
    await TaskRepository(
      target,
      clock: clock.call,
    ).create(const TaskDraft(kind: TaskKind.essential, title: 'Existing'));
  });

  test('restores every table into a different database', () async {
    final parsed = BackupService.parse(backup);
    expect(parsed.taskCount, 3);
    expect(parsed.exportedAt, clock.now.toUtc());
    await BackupService(target).restore(parsed);
    final expected = await dump(source);
    for (final table in tableNames) {
      expect(expected[table], isNotEmpty, reason: table);
    }
    expect(await dump(target), expected);
  });

  test('records the format and schema version', () {
    final root = jsonDecode(backup) as Map<String, dynamic>;
    expect(root['format'], 'amdait-backup');
    expect(root['schemaVersion'], AppDatabase.schemaVersion);
    expect(root['checksum'], crc32(utf8.encode(jsonEncode(root['data']))));
  });

  test('the checksum helper matches the CRC-32 check value', () {
    expect(crc32(ascii.encode('123456789')), 0xCBF43926);
  });

  test('leaves deleted tasks and their rows out', () async {
    final tasks = TaskRepository(source, clock: clock.call);
    for (final task in await tasks.loadTasks(today: monday)) {
      await tasks.setDeleted(task.id, true);
    }
    final data =
        (jsonDecode(await BackupService(source).export())
                as Map<String, dynamic>)['data']
            as Map<String, dynamic>;
    for (final table in tableNames) {
      expect(
        data[table],
        table == 'settings' ? isNotEmpty : isEmpty,
        reason: table,
      );
    }
  });

  Future<void> expectRejected(String content, BackupError error) async {
    final before = await dump(target);
    await expectLater(
      () async => BackupService(target).restore(BackupService.parse(content)),
      throwsA(isA<BackupException>().having((e) => e.error, 'error', error)),
    );
    expect(await dump(target), before);
  }

  test('rejects text that is not JSON', () async {
    await expectRejected('hello', BackupError.notABackup);
    await expectRejected('', BackupError.notABackup);
  });

  test('rejects a truncated file', () async {
    await expectRejected(
      backup.substring(0, backup.length ~/ 2),
      BackupError.notABackup,
    );
  });

  test('rejects JSON from elsewhere', () async {
    for (final content in ['[]', '42', 'null', '{"data": {}}']) {
      await expectRejected(content, BackupError.notABackup);
    }
  });

  test('rejects content that does not match its checksum', () async {
    final root = jsonDecode(backup) as Map<String, dynamic>;
    root['data']['tasks'][0]['title'] = 'changed';
    await expectRejected(jsonEncode(root), BackupError.corrupted);
  });

  test('rejects a newer schema version', () async {
    final newer = tamper(
      backup,
      (_) {},
      header: {'schemaVersion': AppDatabase.schemaVersion + 1},
    );
    await expectRejected(newer, BackupError.tooNew);
  });

  Map<String, dynamic> row(
    Map<String, dynamic> data,
    String table, [
    bool Function(Map<String, dynamic>)? where,
  ]) => (data[table] as List<dynamic>).cast<Map<String, dynamic>>().firstWhere(
    where ?? (_) => true,
  );

  final damage = <String, void Function(Map<String, dynamic>)>{
    'a text where a number belongs': (data) =>
        row(data, 'tasks')['position'] = 'first',
    'a number where a text belongs': (data) => row(data, 'tasks')['title'] = 5,
    'a fractional day': (data) => row(data, 'completions')['day'] = 1.5,
    'a missing required value': (data) =>
        row(data, 'tasks').remove('created_at'),
    'a missing table': (data) => data.remove('pauses'),
    'a row that is not an object': (data) =>
        (data['subtasks'] as List<dynamic>).add(3),
    'an unknown task kind': (data) => row(data, 'tasks')['kind'] = 'weekly',
    'a daily task without a schedule': (data) =>
        data['schedule_revisions'] = <Object>[],
    'a due day before the start day': (data) {
      final task = row(data, 'tasks', (r) => r['due_day'] != null);
      task['due_day'] = (task['start_day'] as int) - 1;
    },
    'duplicate task ids': (data) => (data['tasks'] as List<dynamic>).add(
      Map<String, dynamic>.of(row(data, 'tasks')),
    ),
    'duplicate completions': (data) => (data['completions'] as List<dynamic>)
        .add(Map<String, dynamic>.of(row(data, 'completions'))),
    'duplicate settings keys': (data) => (data['settings'] as List<dynamic>)
        .add(Map<String, dynamic>.of(row(data, 'settings'))),
    'a completion of a missing task': (data) =>
        row(data, 'completions')['task_id'] = 999,
    'a subtask completion of a missing subtask': (data) =>
        row(data, 'subtask_completions')['subtask_id'] = 999,
  };

  for (final MapEntry(key: name, value: edit) in damage.entries) {
    test('rejects $name', () async {
      await expectRejected(tamper(backup, edit), BackupError.corrupted);
    });
  }

  test('restores a backup from before tasks had a time of day', () async {
    final clock = FakeClock(monday);
    final db = await openMemoryDatabase();
    await seed(db, clock);
    final old = tamper(
      await BackupService(db, clock: clock.call).export(),
      (data) {
        for (final task in data['tasks'] as List<dynamic>) {
          (task as Map<String, dynamic>)
            ..remove('window_start')
            ..remove('window_end');
        }
      },
      header: {'schemaVersion': 1},
    );
    await BackupService(db).restore(BackupService.parse(old));
    final tasks = await TaskRepository(db).loadTasks(today: monday);
    expect(tasks, isNotEmpty);
    expect(tasks.every((task) => task.window.isWholeDay), isTrue);
  });

  test('keeps the time of day of a task', () async {
    final db = await openMemoryDatabase();
    const window = DayWindow(start: 960, end: 1080);
    await TaskRepository(db).create(
      const TaskDraft(kind: TaskKind.flexible, title: 'Timed', window: window),
    );
    final service = BackupService(db);
    final backup = await service.export();
    await service.restore(BackupService.parse(backup));
    // The set-up already filled the shared in-memory database.
    final task = (await TaskRepository(
      db,
    ).loadTasks(today: monday)).singleWhere((task) => task.title == 'Timed');
    expect(task.window, window);
    expect(
      () => BackupService.parse(
        tamper(
          backup,
          (data) => row(
            data,
            'tasks',
            (task) => task['title'] == 'Timed',
          )['window_end'] = 900,
        ),
      ),
      throwsA(isA<BackupException>()),
    );
  });
}
