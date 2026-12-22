import 'day.dart';
import 'day_window.dart';
import 'task.dart';
import 'weekdays.dart';

class SubtaskDraft {
  const SubtaskDraft({this.id, required this.title});

  /// Null for a subtask that has not been saved yet.
  final int? id;
  final String title;
}

enum DraftError {
  emptyTitle,
  noWeekdays,
  dueBeforeStart,
  endBeforeStart,
  emptyWindow,
}

/// Editable properties of a task, used for both creating and updating.
class TaskDraft {
  const TaskDraft({
    required this.kind,
    required this.title,
    this.icon,
    this.notes = '',
    this.startDay,
    this.dueDay,
    this.weekdays = Weekdays.everyDay,
    this.endDay,
    this.reminderDaysBefore,
    this.reminderMinutes,
    this.showStreak = true,
    this.window = const DayWindow(),
    this.subtasks = const [],
  });

  factory TaskDraft.fromTask(Task task) => TaskDraft(
    kind: task.kind,
    title: task.title,
    icon: task.icon,
    notes: task.notes,
    startDay: task.startDay,
    dueDay: task.dueDay,
    weekdays: task.recurrence?.latest.weekdays ?? Weekdays.everyDay,
    endDay: task.recurrence?.latest.endDay,
    reminderDaysBefore: task.reminderDaysBefore,
    reminderMinutes: task.reminderMinutes,
    showStreak: task.showStreak,
    window: task.window,
    subtasks: [
      for (final subtask in task.subtasks)
        SubtaskDraft(id: subtask.id, title: subtask.title),
    ],
  );

  final TaskKind kind;
  final String title;
  final String? icon;
  final String notes;

  /// Defaults to today for daily tasks and stays optional for one-time tasks.
  final Day? startDay;
  final Day? dueDay;
  final Weekdays weekdays;
  final Day? endDay;
  final int? reminderDaysBefore;
  final int? reminderMinutes;
  final bool showStreak;
  final DayWindow window;
  final List<SubtaskDraft> subtasks;

  DraftError? validate({required Day today}) {
    if (title.trim().isEmpty) return DraftError.emptyTitle;
    if (kind.isDaily) {
      if (weekdays.isEmpty) return DraftError.noWeekdays;
      if (endDay != null && endDay! < (startDay ?? today)) {
        return DraftError.endBeforeStart;
      }
      if (!window.isValid) return DraftError.emptyWindow;
    }
    if (kind == TaskKind.oneTime &&
        startDay != null &&
        dueDay != null &&
        dueDay! < startDay!) {
      return DraftError.dueBeforeStart;
    }
    return null;
  }

  /// Copy for a new task: same content, but detached from saved subtasks and
  /// from dates that belong to the original.
  TaskDraft duplicated() => TaskDraft(
    kind: kind,
    title: title,
    icon: icon,
    notes: notes,
    weekdays: weekdays,
    showStreak: showStreak,
    window: window,
    reminderDaysBefore: null,
    subtasks: [
      for (final subtask in subtasks) SubtaskDraft(title: subtask.title),
    ],
  );
}
