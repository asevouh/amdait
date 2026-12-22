import 'day.dart';
import 'weekdays.dart';

/// The recurrence rule in force from [effectiveFrom] until the next revision.
///
/// Editing a schedule adds a revision instead of rewriting the rule, so past
/// days keep being judged by the rule that applied to them.
class ScheduleRevision {
  const ScheduleRevision({
    required this.effectiveFrom,
    this.weekdays = Weekdays.everyDay,
    this.endDay,
  });

  final Day effectiveFrom;
  final Weekdays weekdays;

  /// Last day of the recurrence, inclusive. Null repeats indefinitely.
  final Day? endDay;
}

/// A span during which a recurring task is suspended.
class PausePeriod {
  const PausePeriod({required this.start, this.end});

  final Day start;

  /// Last paused day, inclusive. Null while the pause is still open.
  final Day? end;

  bool contains(Day day) => day >= start && (end == null || day <= end!);
}

enum DayStatus {
  done,
  missed,

  /// Scheduled for today and not done yet.
  pending,

  /// Outside the recurrence schedule.
  off,
  paused,
  future,
}

class Recurrence {
  Recurrence({
    required this.startDay,
    required List<ScheduleRevision> revisions,
    this.pauses = const [],
  }) : assert(revisions.isNotEmpty),
       revisions = [...revisions]
         ..sort((a, b) => a.effectiveFrom.compareTo(b.effectiveFrom));

  final Day startDay;

  /// Sorted by effective day.
  final List<ScheduleRevision> revisions;
  final List<PausePeriod> pauses;

  ScheduleRevision get latest => revisions.last;

  ScheduleRevision revisionFor(Day day) => revisions.lastWhere(
    (revision) => revision.effectiveFrom <= day,
    // Moving the start day back exposes days older than the first revision.
    orElse: () => revisions.first,
  );

  bool isPaused(Day day) => pauses.any((pause) => pause.contains(day));

  /// Whether the pattern covers [day], ignoring pauses.
  bool matches(Day day) {
    if (day < startDay) return false;
    final revision = revisionFor(day);
    final end = revision.endDay;
    return (end == null || day <= end) &&
        revision.weekdays.contains(day.weekday);
  }

  /// Whether the task is expected on [day].
  bool isDueOn(Day day) => matches(day) && !isPaused(day);

  DayStatus statusOf(Day day, {required Day today, required Set<int> done}) {
    if (done.contains(day.epoch)) return DayStatus.done;
    if (day > today) return DayStatus.future;
    if (!matches(day)) return DayStatus.off;
    if (isPaused(day)) return DayStatus.paused;
    return day == today ? DayStatus.pending : DayStatus.missed;
  }
}
