import 'package:amdait/domain/recurrence.dart';
import 'package:amdait/domain/weekdays.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/builders.dart';

void main() {
  final workdays = Weekdays.of([DateTime.monday, DateTime.wednesday]);

  test('repeats every day by default, indefinitely', () {
    final rule = recurring(monday);
    for (var offset = 0; offset < 14; offset++) {
      expect(rule.isDueOn(monday + offset), isTrue);
    }
    expect(rule.isDueOn(monday + 3650), isTrue);
    expect(rule.isDueOn(monday.previous), isFalse);
  });

  test('is due only on the chosen weekdays', () {
    final rule = recurring(monday, weekdays: workdays);
    final due = [
      for (var offset = 0; offset < 7; offset++)
        if (rule.isDueOn(monday + offset)) offset,
    ];
    expect(due, [0, 2]);
  });

  test('includes the end day and nothing after it', () {
    final rule = recurring(monday, end: monday + 2);
    expect(rule.isDueOn(monday + 2), isTrue);
    expect(rule.isDueOn(monday + 3), isFalse);
  });

  test('judges each day by the revision in force on it', () {
    final rule = Recurrence(
      startDay: monday,
      revisions: [
        // Deliberately unsorted.
        ScheduleRevision(effectiveFrom: monday + 7, weekdays: workdays),
        ScheduleRevision(effectiveFrom: monday),
      ],
    );
    expect(rule.isDueOn(monday + 1), isTrue);
    expect(rule.isDueOn(monday + 6), isTrue);
    expect(rule.isDueOn(monday + 7), isTrue);
    expect(rule.isDueOn(monday + 8), isFalse);
    expect(rule.latest.weekdays, workdays);
  });

  test('applies the first revision to a start day moved further back', () {
    final rule = Recurrence(
      startDay: monday,
      revisions: [
        ScheduleRevision(effectiveFrom: monday + 7, weekdays: workdays),
      ],
    );
    expect(rule.isDueOn(monday), isTrue);
    expect(rule.isDueOn(monday + 1), isFalse);
  });

  test('is not due during closed or open pauses', () {
    final rule = recurring(
      monday,
      pauses: [
        PausePeriod(start: monday + 1, end: monday + 2),
        PausePeriod(start: monday + 5),
      ],
    );
    final due = [
      for (var offset = 0; offset < 8; offset++) rule.isDueOn(monday + offset),
    ];
    expect(due, [true, false, false, true, true, false, false, false]);
    expect(rule.isDueOn(monday + 400), isFalse);
  });

  test('statusOf distinguishes all six statuses', () {
    final rule = recurring(
      monday,
      weekdays: Weekdays.of([1, 2, 3, 4, 5]),
      pauses: [PausePeriod(start: monday + 2, end: monday + 2)],
    );
    final today = monday + 3;
    DayStatus status(int offset) =>
        rule.statusOf(monday + offset, today: today, done: days([monday]));
    expect(status(0), DayStatus.done);
    expect(status(1), DayStatus.missed);
    expect(status(2), DayStatus.paused);
    expect(status(3), DayStatus.pending);
    expect(status(4), DayStatus.future);
    expect(status(-1), DayStatus.off);
  });

  test('a day off stays off even inside a pause', () {
    final rule = recurring(
      monday,
      weekdays: workdays,
      pauses: [PausePeriod(start: monday)],
    );
    expect(
      rule.statusOf(monday + 1, today: monday + 4, done: {}),
      DayStatus.off,
    );
  });
}
