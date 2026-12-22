import 'package:flutter/material.dart';

import '../../domain/day.dart';
import '../../domain/day_window.dart';
import '../../domain/task.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../common/formatting.dart';
import '../common/mark_control.dart';
import '../common/panel.dart';

/// One task on the main screen, with its subtasks unfolded on demand.
class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.expanded,
    required this.onOpen,
    required this.onMark,
    required this.onSubtaskMark,
    required this.onToggleExpanded,
    this.onFinish,
    this.dragHandle,
  });

  final Task task;
  final bool expanded;
  final VoidCallback onOpen;

  /// Null shows the task without a way to mark it, for days it is not due.
  final ValueChanged<bool>? onMark;
  final void Function(Subtask subtask, bool done) onSubtaskMark;
  final VoidCallback onToggleExpanded;

  /// Ends a long-term goal, which marking it as practiced does not do.
  final VoidCallback? onFinish;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    // A goal that was just finished stays in place for a moment.
    final finished = task.kind == TaskKind.goal && task.isCompleted;
    final done = finished || controller.isDone(task);
    // Practicing a goal does not finish it, so its title is never dimmed.
    final state = controller.windowStateOf(task);
    final closed = !done && onMark != null && state != WindowState.open;
    final dimmed =
        finished ||
        (done && task.kind != TaskKind.goal) ||
        onMark == null ||
        closed;
    final meta = _meta(context, controller, done);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 2, end: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSpacing.touch),
              child: Row(
                children: [
                  if (onMark != null)
                    MarkControl(
                      done: done,
                      shape: MarkShape.of(task.kind),
                      semanticLabel: done
                          ? l10n.markUndone(task.title)
                          : task.kind == TaskKind.goal
                          ? l10n.markPracticed(task.title)
                          : l10n.markDone(task.title),
                      onChanged: finished ? null : onMark,
                    )
                  else
                    const SizedBox(width: 12),
                  TaskIconTile(
                    kind: task.kind,
                    iconKey: task.icon,
                    dimmed: dimmed,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: AppDurations.medium,
                            style: text.bodyLarge!.copyWith(
                              fontWeight: FontWeight.w500,
                              color: dimmed
                                  ? AppColors.textTertiary
                                  : AppColors.text,
                            ),
                            child: Text(
                              task.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ?meta,
                        ],
                      ),
                    ),
                  ),
                  if (dragHandle != null)
                    dragHandle!
                  else ...[
                    if (task.hasSubtasks) _subtaskToggle(context),
                    ?_streak(context, controller),
                    if (onFinish != null && !finished)
                      IconButton(
                        onPressed: onFinish,
                        tooltip: l10n.finishGoalNamed(task.title),
                        icon: Icon(
                          Icons.done_all_rounded,
                          size: 22,
                          color: AppColors.ofKind(task.kind),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (task.hasSubtasks && expanded && dragHandle == null)
          for (final subtask in task.subtasks)
            _SubtaskRow(
              subtask: subtask,
              onChanged: onMark == null
                  ? null
                  : (done) => onSubtaskMark(subtask, done),
            ),
      ],
    );
    // A finished task sinks into the panel while open ones stand out.
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: Material(
        color:
            AppColors.tint(
              AppColors.ofKind(task.kind),
              AppColors.surfaceRaised,
              .1,
            ).withValues(
              alpha: closed
                  ? .6
                  : dimmed
                  ? .35
                  : 1,
            ),
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }

  Widget _subtaskToggle(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      button: true,
      label:
          '${l10n.subtaskProgressLabel(task.doneSubtasks, task.subtasks.length)}، '
          '${expanded ? l10n.hideSubtasks : l10n.showSubtasks}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onToggleExpanded,
        radius: 28,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.touch,
            minHeight: AppSpacing.touch,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${task.doneSubtasks}/${task.subtasks.length}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              AnimatedRotation(
                turns: expanded ? .5 : 0,
                duration: AppDurations.quick,
                child: const Icon(
                  Icons.expand_more_rounded,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _streak(BuildContext context, AppController controller) {
    if (!task.kind.isDaily ||
        !task.showStreak ||
        !controller.settings.showStreaks) {
      return null;
    }
    final count = controller.streakOf(task).current;
    if (count == 0) return null;
    return Semantics(
      label: context.l10n.streakLabel(count),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, end: 8),
        child: Text(
          '🔥 $count',
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: AppColors.amber),
        ),
      ),
    );
  }

  Widget? _meta(BuildContext context, AppController controller, bool done) {
    final l10n = context.l10n;
    final today = controller.today;
    var color = AppColors.textTertiary;
    String? label;

    switch (task.kind) {
      case TaskKind.essential:
      case TaskKind.flexible:
        final recurrence = task.recurrence!;
        final end = recurrence.latest.endDay;
        if (recurrence.isPaused(today)) {
          label = l10n.paused;
        } else if (task.startDay! > today) {
          label = l10n.startsOn(
            Dates.relative(context, task.startDay!, today: today),
          );
        } else if (end != null && end < today) {
          label = l10n.recurrenceEnded;
        } else if (!done && onMark != null) {
          final window = task.window;
          label = switch (controller.windowStateOf(task)) {
            WindowState.before => l10n.windowStarts(
              Dates.time(context, window.start),
            ),
            WindowState.after => l10n.windowEnded(
              Dates.time(context, window.end),
            ),
            WindowState.open =>
              window.hasEnd
                  ? l10n.windowUntil(Dates.time(context, window.end))
                  : null,
          };
        }
      case TaskKind.oneTime:
        if (task.startDay != null && task.startDay! > today) {
          label = l10n.startsOn(
            Dates.relative(context, task.startDay!, today: today),
          );
        } else if (task.dueDay != null && !done) {
          final remaining = task.dueDay! - today;
          if (remaining < 0) {
            label = l10n.overdueBy(-remaining);
            color = AppColors.coral;
          } else {
            label = Dates.relative(context, task.dueDay!, today: today);
            if (remaining <= 2) color = AppColors.amber;
          }
        }
      case TaskKind.goal:
        final days = controller.completionsOf(task.id);
        if (days.isNotEmpty) {
          final last = Day(days.reduce((a, b) => a > b ? a : b));
          label =
              '${l10n.practicedDays(days.length)}، '
              '${l10n.lastPractice(Dates.relative(context, last, today: today))}';
        }
    }
    if (label == null) return null;
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
    );
  }
}

class _SubtaskRow extends StatelessWidget {
  const _SubtaskRow({required this.subtask, required this.onChanged});

  final Subtask subtask;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final done = subtask.isDone;
    final onChanged = this.onChanged;
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged(!done),
      excludeFromSemantics: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 34, end: 14),
        child: Row(
          children: [
            MarkControl(
              done: done,
              shape: MarkShape.box,
              size: 18,
              semanticLabel: done
                  ? l10n.markUndone(subtask.title)
                  : l10n.markDone(subtask.title),
              onChanged: onChanged,
            ),
            Expanded(
              child: Text(
                subtask.title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: done ? AppColors.textTertiary : AppColors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
