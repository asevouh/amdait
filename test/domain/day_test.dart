import 'package:amdait/domain/day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('crosses month and year boundaries', () {
    expect(Day.of(2027, 1, 31).next, Day.of(2027, 2, 1));
    expect(Day.of(2027, 5, 1).previous, Day.of(2027, 4, 30));
    expect(Day.of(2027, 12, 31).next, Day.of(2028, 1, 1));
    expect(Day.of(2028, 1, 1).previous, Day.of(2027, 12, 31));
  });

  test('handles leap years', () {
    expect(Day.of(2028, 2, 28).next, Day.of(2028, 2, 29));
    expect(Day.of(2028, 2, 29).next, Day.of(2028, 3, 1));
    expect(Day.of(2027, 2, 28).next, Day.of(2027, 3, 1));
    expect(Day.of(2100, 2, 28).next, Day.of(2100, 3, 1));
    expect(Day.of(2000, 2, 28).next.dayOfMonth, 29);
    expect(Day.of(2029, 1, 1) - Day.of(2028, 1, 1), 366);
  });

  test('reports ISO weekdays', () {
    expect(Day.of(1970, 1, 1).weekday, DateTime.thursday);
    expect(Day.of(2027, 3, 1).weekday, DateTime.monday);
    expect(Day.of(2027, 3, 7).weekday, DateTime.sunday);
    expect(Day.of(2028, 2, 29).weekday, DateTime.tuesday);
  });

  test('is encoded as days since 1970-01-01', () {
    expect(Day.of(1970, 1, 1).epoch, 0);
    expect(Day.of(1969, 12, 31).epoch, -1);
    expect(Day.of(2000, 3, 1).epoch, 11017);
    expect(const Day(11017).toString(), '2000-03-01');
  });

  test('advances one calendar day at a time across a whole year', () {
    var day = Day.of(2027, 1, 1);
    for (var i = 0; i < 365; i++) {
      final expected = DateTime.utc(2027, 1, 1 + i);
      expect(
        (day.year, day.month, day.dayOfMonth),
        (expected.year, expected.month, expected.day),
      );
      expect(Day.fromDateTime(day.toDateTime()), day);
      day = day.next;
    }
    expect(day, Day.of(2028, 1, 1));
  });

  test('takes the wall-clock date of a DateTime', () {
    final day = Day.of(2027, 3, 1);
    expect(Day.fromDateTime(DateTime(2027, 3, 1)), day);
    expect(Day.fromDateTime(DateTime(2027, 3, 1, 23, 59, 59)), day);
    expect(Day.fromDateTime(DateTime.utc(2027, 3, 1, 23, 59)), day);
    expect(day.toDateTime(), DateTime(2027, 3, 1));
  });

  test('compares and subtracts', () {
    final a = Day.of(2027, 3, 1);
    final b = a + 3;
    expect(b - a, 3);
    expect(a < b && b > a && a <= a && a >= a, isTrue);
    expect([b, a]..sort(), [a, b]);
    expect({a, Day.of(2027, 3, 1)}, hasLength(1));
  });
}
