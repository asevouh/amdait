import 'day.dart';
import 'day_window.dart';
import 'settings.dart';
import 'task.dart';

/// What the main screen shows for one day, derived from the active tasks.
class DayBoard {
  const DayBoard._({
    required this.essential,
    required this.flexible,
    required this.unscheduled,
    required this.oneTime,
    required this.upcoming,
    required this.goals,
    required this.essentialDone,
    required this.essentialTotal,
    required this.flexibleDone,
    required this.flexibleTotal,
  });

  /// [completions] maps a task id to the epoch days in its completion log and
  /// [nowMinutes] is the time of day, which decides what can be done now.
  factory DayBoard.build({
    required Iterable<Task> tasks,
    required Map<int, Set<int>> completions,
    required Day today,
    required int nowMinutes,
    required AppSettings settings,
  }) {
    final essential = <Task>[];
    final flexible = <Task>[];
    final unscheduled = <Task>[];
    final oneTime = <Task>[];
    final upcoming = <Task>[];
    final goals = <Task>[];

    bool isDoneToday(Task task) =>
        completions[task.id]?.contains(today.epoch) ?? false;

    for (final task in tasks) {
      if (task.isArchived) continue;
      switch (task.kind) {
        case TaskKind.essential:
        case TaskKind.flexible:
          if (task.recurrence!.isDueOn(today) || isDoneToday(task)) {
            (task.kind == TaskKind.essential ? essential : flexible).add(task);
          } else {
            unscheduled.add(task);
          }
        case TaskKind.oneTime:
          final completedAt = task.completedAt;
          if (completedAt != null) {
            if (Day.fromDateTime(completedAt) == today) oneTime.add(task);
          } else if (task.startDay != null && task.startDay! > today) {
            upcoming.add(task);
          } else {
            oneTime.add(task);
          }
        case TaskKind.goal:
          if (!task.isCompleted) goals.add(task);
      }
    }

    int byPosition(Task a, Task b) {
      final order = a.position.compareTo(b.position);
      return order != 0 ? order : a.id.compareTo(b.id);
    }

    int byDueDay(Task a, Task b) {
      final (dueA, dueB) = (a.dueDay, b.dueDay);
      if (dueA == dueB) return byPosition(a, b);
      if (dueA == null) return 1;
      if (dueB == null) return -1;
      return dueA.compareTo(dueB);
    }

    // What can be done now comes first, then what opens later today.
    const rank = {
      WindowState.open: 0,
      WindowState.before: 1,
      WindowState.after: 2,
    };
    int byWindow(Task a, Task b) {
      final order = rank[a.window.stateAt(nowMinutes)]!.compareTo(
        rank[b.window.stateAt(nowMinutes)]!,
      );
      return order != 0 ? order : byPosition(a, b);
    }

    essential.sort(byWindow);
    flexible.sort(byWindow);
    unscheduled.sort(byPosition);
    goals.sort(byPosition);
    oneTime.sort(settings.sortOneTimeByDue ? byDueDay : byPosition);
    upcoming.sort((a, b) {
      final order = a.startDay!.compareTo(b.startDay!);
      return order != 0 ? order : byPosition(a, b);
    });

    List<Task> arrange(List<Task> list, bool Function(Task) isDone) =>
        switch (settings.completedDisplay) {
          CompletedDisplay.inPlace => list,
          CompletedDisplay.bottom => [
            ...list.where((task) => !isDone(task)),
            ...list.where(isDone),
          ],
          CompletedDisplay.hidden => [...list.where((task) => !isDone(task))],
        };

    return DayBoard._(
      essential: arrange(essential, isDoneToday),
      flexible: arrange(flexible, isDoneToday),
      unscheduled: unscheduled,
      oneTime: arrange(oneTime, (task) => task.isCompleted),
      upcoming: upcoming,
      goals: goals,
      essentialDone: essential.where(isDoneToday).length,
      essentialTotal: essential.length,
      flexibleDone: flexible.where(isDoneToday).length,
      flexibleTotal: flexible.length,
    );
  }

  final List<Task> essential;
  final List<Task> flexible;

  /// Daily tasks that are paused, ended or not scheduled for this day.
  final List<Task> unscheduled;

  /// Open one-time tasks plus the ones completed on this day.
  final List<Task> oneTime;

  /// One-time tasks whose start day has not come yet.
  final List<Task> upcoming;
  final List<Task> goals;
  final int essentialDone;
  final int essentialTotal;
  final int flexibleDone;
  final int flexibleTotal;

  int get dailyDone => essentialDone + flexibleDone;
  int get dailyTotal => essentialTotal + flexibleTotal;
}
