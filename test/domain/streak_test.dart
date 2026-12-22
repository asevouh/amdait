import 'package:amdait/domain/day.dart';
import 'package:amdait/domain/recurrence.dart';
import 'package:amdait/domain/streak.dart';
import 'package:amdait/domain/weekdays.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/builders.dart';

void main() {
  (int, int) streak(Recurrence rule, Iterable<Day> done, Day today) {
    final result = computeStreak(rule, done: days(done), today: today);
    return (result.current, result.best);
  }

  List<Day> range(Day from, int count) => [
    for (var i = 0; i < count; i++) from + i,
  ];

  test('counts consecutive days', () {
    expect(streak(recurring(monday), range(monday, 3), monday + 2), (3, 3));
  });

  test('is zero without completions or before the start', () {
    expect(streak(recurring(monday), [], monday + 3), (0, 0));
    expect(streak(recurring(monday + 5), [], monday), (0, 0));
  });

  test('an unfinished today does not break it', () {
    expect(streak(recurring(monday), range(monday, 3), monday + 3), (3, 3));
  });

  test('a missed day resets the current count and keeps the best', () {
    final done = [...range(monday, 3), monday + 4];
    expect(streak(recurring(monday), done, monday + 4), (1, 3));
    expect(streak(recurring(monday), range(monday, 3), monday + 4), (0, 3));
  });

  test('back-filling the missed day rejoins the streak', () {
    expect(streak(recurring(monday), range(monday, 5), monday + 4), (5, 5));
  });

  test('days off do not break it', () {
    final rule = recurring(monday, weekdays: Weekdays.of([1, 3]));
    final done = [monday, monday + 2, monday + 7, monday + 9];
    expect(streak(rule, done, monday + 13), (4, 4));
  });

  test('paused days do not break it', () {
    final rule = recurring(
      monday,
      pauses: [PausePeriod(start: monday + 2, end: monday + 9)],
    );
    final done = [monday, monday + 1, monday + 10];
    expect(streak(rule, done, monday + 10), (3, 3));
  });

  test('days after the end day do not break it', () {
    final rule = recurring(monday, end: monday + 1);
    expect(streak(rule, range(monday, 2), monday + 30), (2, 2));
  });

  test('runs across month, year and leap boundaries', () {
    for (final (start, count) in [
      (Day.of(2027, 1, 30), 4),
      (Day.of(2027, 12, 30), 4),
      (Day.of(2028, 2, 27), 4),
    ]) {
      expect(
        streak(recurring(start), range(start, count), start + (count - 1)),
        (count, count),
      );
    }
    final skippedLeapDay = [Day.of(2028, 2, 28), Day.of(2028, 3, 1)];
    expect(
      streak(
        recurring(Day.of(2028, 2, 28)),
        skippedLeapDay,
        Day.of(2028, 3, 1),
      ),
      (1, 1),
    );
  });

  test('ignores completions before the start day', () {
    final done = range(monday + -3, 4);
    expect(streak(recurring(monday), done, monday), (1, 1));
  });

  test('a schedule change does not re-judge earlier days', () {
    final rule = Recurrence(
      startDay: monday,
      revisions: [
        ScheduleRevision(
          effectiveFrom: monday,
          weekdays: Weekdays.of([DateTime.monday]),
        ),
        ScheduleRevision(effectiveFrom: monday + 8),
      ],
    );
    final done = [monday, monday + 7, monday + 8, monday + 9];
    expect(streak(rule, done, monday + 9), (4, 4));
  });
}
