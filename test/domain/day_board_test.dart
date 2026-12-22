import 'package:amdait/domain/day.dart';
import 'package:amdait/domain/day_board.dart';
import 'package:amdait/domain/day_window.dart';
import 'package:amdait/domain/recurrence.dart';
import 'package:amdait/domain/settings.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/weekdays.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/builders.dart';

void main() {
  DayBoard board(
    List<Task> tasks, {
    Map<int, List<Day>> done = const {},
    Day? today,
    int nowMinutes = 12 * 60,
    AppSettings settings = const AppSettings(),
  }) => DayBoard.build(
    tasks: tasks,
    completions: {
      for (final entry in done.entries) entry.key: days(entry.value),
    },
    today: today ?? monday,
    nowMinutes: nowMinutes,
    settings: settings,
  );

  List<int> ids(List<Task> tasks) => [for (final task in tasks) task.id];

  test('separates the four kinds and counts daily progress', () {
    final result = board(
      [
        task(1),
        task(2, kind: TaskKind.flexible),
        task(3, kind: TaskKind.oneTime),
        task(4, kind: TaskKind.goal),
      ],
      done: {
        1: [monday],
      },
    );
    expect(ids(result.essential), [1]);
    expect(ids(result.flexible), [2]);
    expect(ids(result.oneTime), [3]);
    expect(ids(result.goals), [4]);
    expect((result.dailyDone, result.dailyTotal), (1, 2));
    expect(result.essentialTotal + result.flexibleTotal, result.dailyTotal);
  });

  test('unfinished daily tasks do not accumulate on later days', () {
    final result = board([task(1), task(2)], today: monday + 10);
    expect(ids(result.essential), [1, 2]);
    expect(result.oneTime, isEmpty);
    expect((result.dailyDone, result.dailyTotal), (0, 2));
  });

  test('a task missed on its weekday is not carried to a day off', () {
    final rule = recurring(monday, weekdays: Weekdays.of([DateTime.monday]));
    final result = board([task(1, recurrence: rule)], today: monday + 1);
    expect(result.essential, isEmpty);
    expect(ids(result.unscheduled), [1]);
    expect(result.dailyTotal, 0);
  });

  test('paused, ended and not yet started tasks are unscheduled', () {
    final result = board([
      task(
        1,
        recurrence: recurring(monday, pauses: [PausePeriod(start: monday)]),
      ),
      task(2, recurrence: recurring(monday + -5, end: monday + -1)),
      task(3, recurrence: recurring(monday + 1)),
    ]);
    expect(ids(result.unscheduled), [1, 2, 3]);
    expect(result.dailyTotal, 0);
  });

  test('archived tasks and finished goals are not shown', () {
    final result = board([
      task(1, archivedAt: DateTime(2027)),
      task(2, kind: TaskKind.goal, completedAt: monday.toDateTime()),
    ]);
    expect(result.essential, isEmpty);
    expect(result.unscheduled, isEmpty);
    expect(result.goals, isEmpty);
  });

  test('lists future one-time tasks as upcoming, soonest first', () {
    final result = board([
      task(1, kind: TaskKind.oneTime, startDay: monday + 5),
      task(2, kind: TaskKind.oneTime, startDay: monday + 2),
      task(3, kind: TaskKind.oneTime, startDay: monday),
    ]);
    expect(ids(result.upcoming), [2, 1]);
    expect(ids(result.oneTime), [3]);
  });

  test('keeps overdue one-time tasks', () {
    final result = board([
      task(1, kind: TaskKind.oneTime, dueDay: monday + -30),
    ]);
    expect(ids(result.oneTime), [1]);
  });

  test('shows a finished one-time task only on the day it was finished', () {
    final finished = task(
      1,
      kind: TaskKind.oneTime,
      completedAt: DateTime(2027, 3, 1, 23, 59),
    );
    expect(ids(board([finished]).oneTime), [1]);
    expect(board([finished], today: monday + 1).oneTime, isEmpty);
  });

  test('sorts one-time tasks by due day or manually', () {
    final tasks = [
      task(1, kind: TaskKind.oneTime),
      task(2, kind: TaskKind.oneTime, dueDay: monday + 9),
      task(3, kind: TaskKind.oneTime, dueDay: monday + 1),
    ];
    expect(ids(board(tasks).oneTime), [3, 2, 1]);
    const manual = AppSettings(sortOneTimeByDue: false);
    expect(ids(board(tasks, settings: manual).oneTime), [1, 2, 3]);
  });

  test('orders daily tasks by position', () {
    final result = board([task(1, position: 2), task(2, position: 1)]);
    expect(ids(result.essential), [2, 1]);
  });

  for (final (mode, daily, oneTime) in [
    (CompletedDisplay.inPlace, [1, 2], [3, 4]),
    (CompletedDisplay.bottom, [2, 1], [4, 3]),
    (CompletedDisplay.hidden, [2], [4]),
  ]) {
    test('arranges completed tasks when display is ${mode.name}', () {
      final result = board(
        [
          task(1),
          task(2),
          task(3, kind: TaskKind.oneTime, completedAt: monday.toDateTime()),
          task(4, kind: TaskKind.oneTime),
        ],
        done: {
          1: [monday],
        },
        settings: AppSettings(completedDisplay: mode),
      );
      expect(ids(result.essential), daily);
      expect(ids(result.oneTime), oneTime);
      expect((result.dailyDone, result.dailyTotal), (1, 2));
    });
  }

  test('lists what can be done now before what is closed', () {
    final tasks = [
      task(1, window: const DayWindow(end: 600)),
      task(2, window: const DayWindow(start: 960)),
      task(3),
    ];
    expect(ids(board(tasks, nowMinutes: 720).essential), [3, 2, 1]);
    expect(ids(board(tasks, nowMinutes: 960).essential), [2, 3, 1]);
    expect(ids(board(tasks, nowMinutes: 0).essential), [1, 3, 2]);
    expect(board(tasks, nowMinutes: 720).dailyTotal, 3);
  });
}
