import 'day.dart';
import 'recurrence.dart';

class Streak {
  const Streak({required this.current, required this.best});

  static const Streak zero = Streak(current: 0, best: 0);

  final int current;
  final int best;
}

/// Counts consecutive commitments from the start day through [today].
///
/// Only a missed day resets the count. Days off, paused days and an unfinished
/// today leave it untouched.
Streak computeStreak(
  Recurrence recurrence, {
  required Set<int> done,
  required Day today,
}) {
  var current = 0;
  var best = 0;
  for (var day = recurrence.startDay; day <= today; day = day.next) {
    switch (recurrence.statusOf(day, today: today, done: done)) {
      case DayStatus.done:
        current++;
        if (current > best) best = current;
      case DayStatus.missed:
        current = 0;
      case DayStatus.pending:
      case DayStatus.off:
      case DayStatus.paused:
      case DayStatus.future:
        break;
    }
  }
  return Streak(current: current, best: best);
}
