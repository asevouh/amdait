import 'package:amdait/domain/day.dart';
import 'package:amdait/domain/day_window.dart';
import 'package:amdait/domain/recurrence.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/weekdays.dart';

/// A Monday used as the reference day of most tests.
final Day monday = Day.of(2027, 3, 1);

Set<int> days(Iterable<Day> list) => {for (final day in list) day.epoch};

Recurrence recurring(
  Day start, {
  Weekdays weekdays = Weekdays.everyDay,
  Day? end,
  List<PausePeriod> pauses = const [],
}) => Recurrence(
  startDay: start,
  revisions: [
    ScheduleRevision(effectiveFrom: start, weekdays: weekdays, endDay: end),
  ],
  pauses: pauses,
);

Task task(
  int id, {
  TaskKind kind = TaskKind.essential,
  int? position,
  Day? startDay,
  Day? dueDay,
  DateTime? completedAt,
  DateTime? archivedAt,
  Recurrence? recurrence,
  DayWindow window = const DayWindow(),
}) => Task(
  id: id,
  kind: kind,
  title: 'Task $id',
  createdAt: DateTime(2027),
  position: position ?? id,
  startDay: startDay,
  dueDay: dueDay,
  completedAt: completedAt,
  archivedAt: archivedAt,
  window: window,
  recurrence: kind.isDaily ? recurrence ?? recurring(monday) : null,
);
