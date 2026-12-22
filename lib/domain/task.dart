import 'day.dart';
import 'day_window.dart';
import 'recurrence.dart';

enum TaskKind {
  essential,
  flexible,
  oneTime,
  goal;

  bool get isDaily => this == essential || this == flexible;
}

class Subtask {
  const Subtask({required this.id, required this.title, required this.isDone});

  final int id;
  final String title;

  /// For daily tasks this reflects today; for other kinds it is persistent.
  final bool isDone;
}

/// Definition of a task. What was accomplished on which day lives in the
/// completion log, never here.
class Task {
  const Task({
    required this.id,
    required this.kind,
    required this.title,
    required this.createdAt,
    this.icon,
    this.notes = '',
    this.position = 0,
    this.startDay,
    this.dueDay,
    this.reminderDaysBefore,
    this.reminderMinutes,
    this.showStreak = true,
    this.window = const DayWindow(),
    this.completedAt,
    this.archivedAt,
    this.subtasks = const [],
    this.recurrence,
  });

  final int id;
  final TaskKind kind;
  final String title;
  final DateTime createdAt;

  /// Key in the icon catalog. Null uses the default icon of the kind.
  final String? icon;
  final String notes;
  final int position;
  final Day? startDay;
  final Day? dueDay;

  /// How many days before [dueDay] to remind. Null disables the reminder.
  final int? reminderDaysBefore;

  /// Minutes after midnight. Null uses the time chosen in the settings.
  final int? reminderMinutes;
  final bool showStreak;

  /// Time of day of a daily task. Other kinds always have the whole day.
  final DayWindow window;

  /// Set when a one-time task or a goal is finished.
  final DateTime? completedAt;
  final DateTime? archivedAt;
  final List<Subtask> subtasks;

  /// Present if and only if the task is daily.
  final Recurrence? recurrence;

  bool get isCompleted => completedAt != null;
  bool get isArchived => archivedAt != null;
  int get doneSubtasks => subtasks.where((subtask) => subtask.isDone).length;
  bool get hasSubtasks => subtasks.isNotEmpty;
  bool get allSubtasksDone => hasSubtasks && doneSubtasks == subtasks.length;
}
