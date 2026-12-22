import 'package:amdait/domain/day.dart';

/// A clock that only moves when a test moves it.
class FakeClock {
  FakeClock(Day day) : now = _noon(day);

  DateTime now;

  Day get today => Day.fromDateTime(now);

  DateTime call() => now;

  void goTo(Day day) => now = _noon(day);

  void advance(Duration duration) => now = now.add(duration);

  static DateTime _noon(Day day) =>
      DateTime(day.year, day.month, day.dayOfMonth, 12);
}
