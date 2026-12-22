import 'package:amdait/data/app_database.dart';
import 'package:amdait/data/task_repository.dart';
import 'package:amdait/domain/day.dart';
import 'package:amdait/domain/recurrence.dart';
import 'package:amdait/domain/streak.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:amdait/domain/weekdays.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/builders.dart';
import '../support/database.dart';
import '../support/fake_clock.dart';

void main() {
  late Database db;
  late FakeClock clock;
  late TaskRepository repository;

  setUp(() async {
    db = await openMemoryDatabase();
    clock = FakeClock(monday);
    repository = TaskRepository(db, clock: clock.call);
  });

  Future<Task> load(int id) async => (await repository.loadTasks(
    today: clock.today,
  )).singleWhere((task) => task.id == id);

  Future<Set<int>> log(int id) async =>
      (await repository.loadCompletions(taskId: id))[id] ?? {};

  Future<int> add(
    TaskKind kind, {
    List<String> steps = const [],
    Day? startDay,
    Weekdays weekdays = Weekdays.everyDay,
  }) => repository.create(
    TaskDraft(
      kind: kind,
      title: 'Task',
      startDay: startDay,
      weekdays: weekdays,
      subtasks: [for (final step in steps) SubtaskDraft(title: step)],
    ),
  );

  /// Saves the task again after changing some of its editable properties.
  Future<void> edit(
    int id, {
    TaskKind? kind,
    Weekdays? weekdays,
    Day? startDay,
    List<SubtaskDraft>? subtasks,
  }) async {
    final old = TaskDraft.fromTask(await load(id));
    await repository.update(
      id,
      TaskDraft(
        kind: kind ?? old.kind,
        title: old.title,
        startDay: startDay ?? old.startDay,
        weekdays: weekdays ?? old.weekdays,
        endDay: old.endDay,
        subtasks: subtasks ?? old.subtasks,
      ),
    );
  }

  Future<List<bool>> ticks(int id) async => [
    for (final subtask in (await load(id)).subtasks) subtask.isDone,
  ];

  Future<List<DayStatus>> statuses(int id, int count) async {
    final recurrence = (await load(id)).recurrence!;
    final done = await log(id);
    return [
      for (var i = 0; i < count; i++)
        recurrence.statusOf(monday + i, today: clock.today, done: done),
    ];
  }

  Future<Streak> streak(int id) async => computeStreak(
    (await load(id)).recurrence!,
    done: await log(id),
    today: clock.today,
  );

  group('creating and updating', () {
    test('stores every property of a one-time task', () async {
      final id = await repository.create(
        TaskDraft(
          kind: TaskKind.oneTime,
          title: '  Report  ',
          icon: 'book',
          notes: ' Notes ',
          startDay: monday + 1,
          dueDay: monday + 4,
          reminderDaysBefore: 2,
          reminderMinutes: 600,
          showStreak: false,
          subtasks: const [
            SubtaskDraft(title: ' One '),
            SubtaskDraft(title: '   '),
            SubtaskDraft(title: 'Two'),
          ],
        ),
      );
      final task = await load(id);
      expect(
        (task.title, task.icon, task.notes, task.showStreak),
        ('Report', 'book', 'Notes', false),
      );
      expect((task.startDay, task.dueDay), (monday + 1, monday + 4));
      expect((task.reminderDaysBefore, task.reminderMinutes), (2, 600));
      expect(task.subtasks.map((s) => s.title), ['One', 'Two']);
      expect(task.recurrence, isNull);
      expect(task.createdAt, clock.now);
    });

    test('starts a daily task today, repeating every day', () async {
      for (final kind in [TaskKind.essential, TaskKind.flexible]) {
        final task = await load(await add(kind));
        expect(task.kind, kind);
        expect(task.startDay, monday);
        expect(task.recurrence!.startDay, monday);
        expect(task.recurrence!.latest.weekdays, Weekdays.everyDay);
        expect(task.recurrence!.latest.endDay, isNull);
      }
    });

    test('creates a goal without dates or schedule', () async {
      final task = await load(await add(TaskKind.goal, startDay: monday));
      expect((task.startDay, task.dueDay, task.recurrence), (null, null, null));
    });

    test('updates the editable properties', () async {
      final id = await add(TaskKind.oneTime);
      await repository.update(
        id,
        TaskDraft(kind: TaskKind.oneTime, title: 'New', dueDay: monday + 3),
      );
      final task = await load(id);
      expect((task.title, task.dueDay), ('New', monday + 3));
    });

    test('keeps the order given by reorder and appends new tasks', () async {
      final a = await add(TaskKind.essential);
      final b = await add(TaskKind.essential);
      final c = await add(TaskKind.essential);
      await repository.reorder([c, a, b]);
      final d = await add(TaskKind.essential);
      final tasks = await repository.loadTasks(today: monday)
        ..sort((x, y) => x.position.compareTo(y.position));
      expect(tasks.map((t) => t.id), [c, a, b, d]);
    });
  });

  group('completing', () {
    test('twice on the same day records one completion', () async {
      final id = await add(TaskKind.essential);
      await repository.setDone(id, day: monday, done: true);
      clock.advance(const Duration(hours: 1));
      await repository.setDone(id, day: monday, done: true);
      expect(await db.query('completions'), hasLength(1));
      await repository.setDone(id, day: monday, done: false);
      expect(await log(id), isEmpty);
    });

    test('a future day is refused', () async {
      final daily = await add(TaskKind.essential);
      final goal = await add(TaskKind.goal);
      await expectLater(
        repository.setDone(daily, day: monday + 1, done: true),
        throwsArgumentError,
      );
      await expectLater(
        repository.setPracticed(goal, day: monday + 1, practiced: true),
        throwsArgumentError,
      );
      expect(await db.query('completions'), isEmpty);
    });

    test('a subtask on a future day is refused', () async {
      final id = await add(TaskKind.essential, steps: ['a', 'b']);
      final first = (await load(id)).subtasks.first.id;
      await expectLater(
        repository.setSubtaskDone(id, first, day: monday + 1, done: true),
        throwsArgumentError,
      );
      expect(await db.query('subtask_completions'), isEmpty);
    });

    test('the parent marks and unmarks all subtasks', () async {
      for (final kind in [TaskKind.essential, TaskKind.oneTime]) {
        final id = await add(kind, steps: ['a', 'b']);
        await repository.setDone(id, day: monday, done: true);
        expect(await ticks(id), [true, true]);
        await repository.setDone(id, day: monday, done: false);
        expect(await ticks(id), [false, false]);
      }
    });

    test('the last subtask completes a daily task and reopening', () async {
      final id = await add(TaskKind.flexible, steps: ['a', 'b']);
      final [a, b] = [for (final s in (await load(id)).subtasks) s.id];
      await repository.setSubtaskDone(id, a, day: monday, done: true);
      expect(await log(id), isEmpty);
      await repository.setSubtaskDone(id, b, day: monday, done: true);
      expect(await log(id), {monday.epoch});
      await repository.setSubtaskDone(id, a, day: monday, done: false);
      expect(await log(id), isEmpty);
      expect(await ticks(id), [false, true]);
    });

    test('the last subtask completes a one-time task', () async {
      final id = await add(TaskKind.oneTime, steps: ['a', 'b']);
      final [a, b] = [for (final s in (await load(id)).subtasks) s.id];
      await repository.setSubtaskDone(id, a, day: monday, done: true);
      expect((await load(id)).isCompleted, isFalse);
      await repository.setSubtaskDone(id, b, day: monday, done: true);
      expect((await load(id)).completedAt, clock.now);
      await repository.setSubtaskDone(id, b, day: monday, done: false);
      expect((await load(id)).isCompleted, isFalse);
    });

    test('daily subtasks start over the next day, keeping history', () async {
      final id = await add(TaskKind.essential, steps: ['a', 'b']);
      await repository.setDone(id, day: monday, done: true);
      clock.goTo(monday + 1);
      expect(await ticks(id), [false, false]);
      expect(await db.query('subtask_completions'), hasLength(2));
      expect(await log(id), {monday.epoch});
    });

    test('one-time and goal subtasks persist across days', () async {
      for (final kind in [TaskKind.oneTime, TaskKind.goal]) {
        final id = await add(kind, steps: ['a', 'b']);
        final first = (await load(id)).subtasks.first.id;
        await repository.setSubtaskDone(
          id,
          first,
          day: clock.today,
          done: true,
        );
        clock.advance(const Duration(days: 3));
        expect(await ticks(id), [true, false]);
      }
    });

    test('finishing every stage does not finish a goal', () async {
      final id = await add(TaskKind.goal, steps: ['a', 'b']);
      for (final subtask in (await load(id)).subtasks) {
        await repository.setSubtaskDone(
          id,
          subtask.id,
          day: monday,
          done: true,
        );
      }
      expect((await load(id)).isCompleted, isFalse);
      expect(await log(id), isEmpty);
    });

    test('goal practice is independent of its stages', () async {
      final id = await add(TaskKind.goal, steps: ['a']);
      await repository.setPracticed(id, day: monday, practiced: true);
      await repository.setPracticed(id, day: monday, practiced: true);
      clock.goTo(monday + 2);
      await repository.setPracticed(id, day: monday + 2, practiced: true);
      expect(await log(id), days([monday, monday + 2]));
      expect(await ticks(id), [false]);
      expect((await load(id)).isCompleted, isFalse);
      await repository.setPracticed(id, day: monday, practiced: false);
      expect(await log(id), days([monday + 2]));
    });

    test('finishing a goal leaves its stages alone', () async {
      final id = await add(TaskKind.goal, steps: ['a']);
      await repository.setDone(id, day: monday, done: true);
      expect((await load(id)).isCompleted, isTrue);
      expect(await ticks(id), [false]);
    });
  });

  group('undo', () {
    for (final kind in [TaskKind.essential, TaskKind.oneTime]) {
      test('restores a partly done ${kind.name} task exactly', () async {
        final id = await add(kind, steps: ['a', 'b']);
        final first = (await load(id)).subtasks.first.id;
        await repository.setSubtaskDone(id, first, day: monday, done: true);
        final before = await dump(db);
        final snapshot = await repository.setDone(id, day: monday, done: true);
        await repository.restoreProgress(snapshot);
        expect(await dump(db), before);
      });

      test('restores a done ${kind.name} task with its timestamp', () async {
        final id = await add(kind, steps: ['a', 'b']);
        await repository.setDone(id, day: monday, done: true);
        final before = await dump(db);
        clock.advance(const Duration(hours: 2));
        final snapshot = await repository.setDone(id, day: monday, done: false);
        await repository.restoreProgress(snapshot);
        expect(await dump(db), before);
      });
    }

    test('restores a removed practice day', () async {
      final id = await add(TaskKind.goal);
      await repository.setPracticed(id, day: monday, practiced: true);
      final before = await dump(db);
      final snapshot = await repository.setPracticed(
        id,
        day: monday,
        practiced: false,
      );
      await repository.restoreProgress(snapshot);
      expect(await dump(db), before);
    });
  });

  group('editing subtasks', () {
    test('keeps earlier completions when renaming, removing, adding', () async {
      final id = await add(TaskKind.essential, steps: ['a', 'b']);
      await repository.setDone(id, day: monday, done: true);
      final [a, _] = [for (final s in (await load(id)).subtasks) s.id];
      await edit(
        id,
        subtasks: [
          SubtaskDraft(id: a, title: 'renamed'),
          const SubtaskDraft(title: 'c'),
        ],
      );
      final task = await load(id);
      expect(task.subtasks.map((s) => s.title), ['renamed', 'c']);
      expect(await ticks(id), [true, false]);
      expect(await db.query('subtask_completions'), hasLength(2));
      expect(await log(id), {monday.epoch});
    });
  });

  group('schedules', () {
    test('a change does not alter how past days are judged', () async {
      final id = await add(TaskKind.essential);
      await repository.setDone(id, day: monday, done: true);
      clock.goTo(monday + 3);
      await edit(id, weekdays: Weekdays.of([DateTime.sunday]));
      expect(await statuses(id, 5), [
        DayStatus.done,
        DayStatus.missed,
        DayStatus.missed,
        DayStatus.off,
        DayStatus.future,
      ]);
      expect((await load(id)).startDay, monday);
    });

    test('several changes keep each period under its own rule', () async {
      final id = await add(
        TaskKind.essential,
        weekdays: Weekdays.of([DateTime.monday]),
      );
      clock.goTo(monday + 2);
      await edit(id, weekdays: Weekdays.everyDay);
      await edit(id, weekdays: Weekdays.of([DateTime.thursday]));
      await edit(id, weekdays: Weekdays.everyDay);
      clock.goTo(monday + 4);
      expect(await statuses(id, 5), [
        DayStatus.missed,
        DayStatus.off,
        DayStatus.missed,
        DayStatus.missed,
        DayStatus.pending,
      ]);
    });

    test('saving without a schedule change adds no revision', () async {
      final id = await add(TaskKind.essential);
      clock.goTo(monday + 3);
      await edit(id);
      expect(await db.query('schedule_revisions'), hasLength(1));
    });

    test('a pause and resume leave no missed days', () async {
      final id = await add(TaskKind.essential);
      await repository.setDone(id, day: monday, done: true);
      clock.goTo(monday + 1);
      await repository.setPaused(id, true);
      clock.goTo(monday + 4);
      expect((await load(id)).recurrence!.isDueOn(clock.today), isFalse);
      await repository.setPaused(id, false);
      expect(await statuses(id, 5), [
        DayStatus.done,
        DayStatus.paused,
        DayStatus.paused,
        DayStatus.paused,
        DayStatus.pending,
      ]);
      await repository.setDone(id, day: clock.today, done: true);
      expect((await streak(id)).current, 2);
    });

    test('pausing and resuming on the same day changes nothing', () async {
      final id = await add(TaskKind.essential);
      await repository.setPaused(id, true);
      await repository.setPaused(id, true);
      await repository.setPaused(id, false);
      expect((await load(id)).recurrence!.isDueOn(monday), isTrue);
      expect(await db.query('pauses'), isEmpty);
    });
  });

  group('changing the kind', () {
    test('daily to one-time and back creates no missed days', () async {
      final id = await add(TaskKind.essential);
      await repository.setDone(id, day: monday, done: true);
      clock.goTo(monday + 1);
      await edit(id, kind: TaskKind.oneTime);
      expect((await load(id)).recurrence, isNull);
      clock.goTo(monday + 5);
      await edit(id, kind: TaskKind.essential);
      expect((await load(id)).startDay, monday);
      expect(await statuses(id, 6), [
        DayStatus.done,
        DayStatus.paused,
        DayStatus.paused,
        DayStatus.paused,
        DayStatus.paused,
        DayStatus.pending,
      ]);
      expect((await streak(id)).current, 1);
    });

    test(
      'keeps a start day that was moved back before the round trip',
      () async {
        clock.goTo(monday + 5);
        final id = await add(TaskKind.essential);
        await edit(id, startDay: monday);
        await edit(id, kind: TaskKind.oneTime);
        await edit(id, kind: TaskKind.essential);
        expect((await load(id)).startDay, monday);
      },
    );

    test('a one-time task turned daily starts today', () async {
      final id = await add(TaskKind.oneTime, startDay: monday);
      await repository.setDone(id, day: monday, done: true);
      clock.goTo(monday + 4);
      await edit(id, kind: TaskKind.essential);
      final task = await load(id);
      expect(task.startDay, monday + 4);
      expect(task.completedAt, isNull);
    });

    test('daily and goal share the completion log', () async {
      final id = await add(TaskKind.essential, steps: ['a', 'b']);
      final first = (await load(id)).subtasks.first.id;
      await repository.setDone(id, day: monday, done: true);
      clock.goTo(monday + 1);
      await repository.setSubtaskDone(id, first, day: clock.today, done: true);
      await edit(id, kind: TaskKind.goal);
      expect(await log(id), {monday.epoch});
      expect(await ticks(id), [true, false]);
      await repository.setPracticed(id, day: clock.today, practiced: true);
      await edit(id, kind: TaskKind.essential);
      expect(await log(id), days([monday, monday + 1]));
      expect(await ticks(id), [true, false]);
      expect((await streak(id)).current, 2);
    });
  });

  group('archiving and deleting', () {
    test('archives and restores', () async {
      final id = await add(TaskKind.essential);
      await repository.setArchived(id, true);
      expect((await load(id)).isArchived, isTrue);
      await repository.setArchived(id, false);
      expect((await load(id)).isArchived, isFalse);
    });

    test('a deletion can be undone without losing history', () async {
      final id = await add(TaskKind.essential, steps: ['a']);
      await repository.setDone(id, day: monday, done: true);
      await repository.setDeleted(id, true);
      expect(await repository.loadTasks(today: monday), isEmpty);
      await repository.setDeleted(id, false);
      expect(await log(id), {monday.epoch});
      expect(await ticks(id), [true]);
    });

    test('purges only deletions that are at least a day old', () async {
      final id = await add(TaskKind.essential, steps: ['a']);
      final kept = await add(TaskKind.goal);
      await repository.setDone(id, day: monday, done: true);
      await repository.setDeleted(id, true);
      clock.advance(const Duration(hours: 23));
      await repository.purgeDeleted();
      expect(await db.query('tasks'), hasLength(2));
      clock.advance(const Duration(hours: 2));
      await repository.purgeDeleted();
      expect((await db.query('tasks')).single['id'], kept);
      for (final table in [
        'schedule_revisions',
        'completions',
        'subtasks',
        'subtask_completions',
      ]) {
        expect(await db.query(table), isEmpty, reason: table);
      }
    });
  });

  test('two connections share one completion and notice changes', () async {
    final path = await temporaryDatabasePath();
    final first = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    addTearDown(first.close);
    final second = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(second.close);
    final app = TaskRepository(first, clock: clock.call);
    final widget = TaskRepository(second, clock: clock.call);
    final id = await app.create(
      const TaskDraft(kind: TaskKind.essential, title: 'a'),
    );
    await app.setDone(id, day: monday, done: true);
    final counter = await app.externalChangeCounter();
    expect(await app.externalChangeCounter(), counter);

    await widget.setDone(id, day: monday, done: true);
    expect(await first.query('completions'), hasLength(1));

    await widget.setDone(id, day: monday, done: false);
    expect(await app.externalChangeCounter(), isNot(counter));
    expect(await app.loadCompletions(), isEmpty);
  });
}
