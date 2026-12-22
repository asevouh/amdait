import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/day.dart';
import '../../domain/recurrence.dart';
import '../../domain/task.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../common/app_sheet.dart';
import '../common/formatting.dart';
import '../common/mark_control.dart';
import '../common/task_actions.dart';
import '../common/panel.dart';
import 'month_calendar.dart';

/// Shows everything about a task, with its actions and history.
///
/// [context] must be the one of the screen: it is used for the actions that
/// outlive the sheet.
Future<void> showTaskDetails(BuildContext context, int taskId) =>
    showAppSheet<void>(
      context,
      builder: (_) => _TaskDetails(taskId: taskId, screenContext: context),
    );

/// Share of the screen height the sheet may cover.
const double _maxHeightFactor = .9;

class _TaskDetails extends StatefulWidget {
  const _TaskDetails({required this.taskId, required this.screenContext});

  final int taskId;
  final BuildContext screenContext;

  @override
  State<_TaskDetails> createState() => _TaskDetailsState();
}

class _TaskDetailsState extends State<_TaskDetails> {
  bool _closing = false;

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.pop(context);
  }

  /// For a task that vanished while the sheet was open, possibly underneath
  /// another route.
  void _dismissLater() {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context)!;
      route.isCurrent
          ? Navigator.pop(context)
          : Navigator.removeRoute(context, route);
    });
  }

  /// Closes the sheet and runs an action on the screen underneath.
  void _leave(Future<void> Function(BuildContext context) action) {
    final screen = widget.screenContext;
    _close();
    if (screen.mounted) action(screen);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final task = controller.taskById(widget.taskId);
    if (task == null) {
      _dismissLater();
      return const SizedBox.shrink();
    }

    final maxHeight = MediaQuery.sizeOf(context).height * _maxHeightFactor;
    return Theme(
      data: AppTheme.ofKind(task.kind),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 8, bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _content(context, controller, task),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    AppController controller,
    Task task,
  ) {
    final l10n = context.l10n;
    final isGoal = task.kind == TaskKind.goal;
    final isDaily = task.kind.isDaily;

    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: child,
    );

    return [
      inset(_Header(task: task, controller: controller)),
      const SizedBox(height: 16),
      _panel(_actions(context, controller, task), vertical: 6),
      if (task.isCompleted) ...[
        const SizedBox(height: 16),
        inset(
          FilledButton.tonalIcon(
            onPressed: () => controller.setDone(task, false),
            icon: const Icon(Icons.replay_rounded),
            label: Text(l10n.detailsReopen, textAlign: TextAlign.center),
          ),
        ),
      ] else if (isGoal && !task.isArchived) ...[
        const SizedBox(height: 16),
        inset(_PracticeButton(goal: task, controller: controller)),
        const SizedBox(height: 8),
        inset(
          OutlinedButton.icon(
            onPressed: () =>
                _leave((screen) => TaskActions.finish(screen, task)),
            icon: const Icon(Icons.done_all_rounded),
            label: Text(l10n.finishGoal, textAlign: TextAlign.center),
          ),
        ),
      ],
      if (task.notes.isNotEmpty) ...[
        const SizedBox(height: 12),
        _panel(
          inset(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                _SectionTitle(l10n.editorNotes),
                SelectableText(
                  task.notes,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ),
      ],
      if (task.hasSubtasks) ...[
        const SizedBox(height: 12),
        _panel(Column(children: _subtasks(context, controller, task))),
      ],
      if (isDaily && controller.settings.showStreaks && task.showStreak) ...[
        const SizedBox(height: 12),
        _panel(inset(_Streaks(task: task, controller: controller))),
      ],
      if (isGoal) ...[
        const SizedBox(height: 12),
        _panel(inset(_Practice(goal: task, controller: controller))),
      ],
      if (isDaily || isGoal) ...[
        const SizedBox(height: 12),
        _panel(_calendar(context, controller, task), vertical: 10),
      ],
    ];
  }

  Widget _panel(Widget child, {double vertical = 14}) => Panel(
    margin: const EdgeInsets.symmetric(horizontal: 12),
    padding: EdgeInsets.symmetric(vertical: vertical),
    child: SizedBox(width: double.infinity, child: child),
  );

  Widget _actions(BuildContext context, AppController controller, Task task) {
    final l10n = context.l10n;
    final paused = task.recurrence?.isPaused(controller.today) ?? false;
    final actions = [
      _Action(
        icon: Icons.edit_outlined,
        label: l10n.edit,
        onTap: () => _leave((screen) => TaskActions.edit(screen, task)),
      ),
      _Action(
        icon: Icons.content_copy_rounded,
        label: l10n.duplicate,
        onTap: () => _leave((screen) => TaskActions.duplicate(screen, task)),
      ),
      if (task.kind.isDaily && !task.isArchived)
        _Action(
          icon: paused
              ? Icons.play_arrow_rounded
              : Icons.pause_circle_outline_rounded,
          label: paused ? l10n.resume : l10n.pause,
          onTap: () => controller.setPaused(task.id, !paused),
        ),
      if (task.isArchived)
        _Action(
          icon: Icons.unarchive_outlined,
          label: l10n.detailsRestore,
          onTap: () => controller.setArchived(task.id, false),
        )
      else
        _Action(
          icon: Icons.archive_outlined,
          label: l10n.archive,
          onTap: () => _leave((screen) => TaskActions.archive(screen, task)),
        ),
      _Action(
        icon: Icons.delete_outline_rounded,
        label: l10n.delete,
        color: AppColors.coral,
        onTap: () => _leave((screen) => TaskActions.delete(screen, task)),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Large text gets a second row instead of crushed labels.
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final minWidth = AppSpacing.touch * math.max(1, scale);
          final columns = (constraints.maxWidth / minWidth).floor().clamp(
            1,
            actions.length,
          );
          final width = constraints.maxWidth / columns;
          return Wrap(
            alignment: WrapAlignment.center,
            runSpacing: 4,
            children: [
              for (final action in actions)
                SizedBox(width: width, child: action),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _subtasks(
    BuildContext context,
    AppController controller,
    Task task,
  ) {
    final l10n = context.l10n;
    final start = task.recurrence?.startDay;
    final enabled =
        !task.isArchived && (start == null || start <= controller.today);
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        child: Row(
          children: [
            Expanded(
              child: _SectionTitle(
                task.kind == TaskKind.goal
                    ? l10n.editorStages
                    : l10n.editorSubtasks,
              ),
            ),
            Text(
              l10n.dailyProgress(task.doneSubtasks, task.subtasks.length),
              semanticsLabel: l10n.subtaskProgressLabel(
                task.doneSubtasks,
                task.subtasks.length,
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      const SizedBox(height: 4),
      for (final subtask in task.subtasks)
        _SubtaskRow(
          key: ValueKey('details-subtask-${subtask.id}'),
          subtask: subtask,
          onChanged: enabled
              ? (done) =>
                    TaskActions.setSubtaskDone(context, task, subtask, done)
              : null,
        ),
    ];
  }

  Widget _calendar(BuildContext context, AppController controller, Task task) {
    final l10n = context.l10n;
    final today = controller.today;
    final done = controller.completionsOf(task.id);
    final recurrence = task.recurrence;
    final isGoal = recurrence == null;

    String label(CalendarDayState state) => switch (state) {
      CalendarDayState.done =>
        isGoal ? l10n.calendarPracticed : l10n.calendarDone,
      CalendarDayState.missed => l10n.calendarMissed,
      CalendarDayState.pending => l10n.calendarPending,
      CalendarDayState.off => l10n.calendarOff,
      CalendarDayState.paused => l10n.calendarPaused,
      CalendarDayState.idle => l10n.calendarNotPracticed,
      CalendarDayState.future => l10n.calendarFuture,
    };

    CalendarDayState stateOf(Day day) {
      if (recurrence == null) {
        if (done.contains(day.epoch)) return CalendarDayState.done;
        return day > today ? CalendarDayState.future : CalendarDayState.idle;
      }
      // Coming days look alike, whatever the schedule says about them.
      if (day > today) return CalendarDayState.future;
      return switch (controller.dayStatus(task, day)) {
        DayStatus.done => CalendarDayState.done,
        DayStatus.missed => CalendarDayState.missed,
        DayStatus.pending => CalendarDayState.pending,
        DayStatus.off => CalendarDayState.off,
        DayStatus.paused => CalendarDayState.paused,
        DayStatus.future => CalendarDayState.future,
      };
    }

    // A goal may have been practiced before it was written down here.
    var firstDay = recurrence?.startDay;
    if (firstDay == null) {
      final created = Day.fromDateTime(task.createdAt);
      firstDay =
          done.fold<Day>(
            created,
            (first, epoch) => epoch < first.epoch ? Day(epoch) : first,
          ) +
          -365;
    }

    bool canTap(Day day) {
      final state = stateOf(day);
      return switch (state) {
        CalendarDayState.done ||
        CalendarDayState.missed ||
        CalendarDayState.pending ||
        CalendarDayState.idle => day <= today,
        CalendarDayState.off ||
        CalendarDayState.paused ||
        CalendarDayState.future => false,
      };
    }

    return MonthCalendar(
      today: today,
      firstDay: firstDay,
      firstWeekday: controller.settings.firstWeekday,
      stateOf: stateOf,
      stateLabel: label,
      canTap: canTap,
      onTap: (day) async {
        final record = !done.contains(day.epoch);
        if (record &&
            day == today &&
            !await TaskActions.confirmWindow(context, task)) {
          return;
        }
        recurrence == null
            ? controller.setPracticed(task, record, day: day)
            : controller.setDone(task, record, day: day);
      },
      legend: isGoal
          ? const [CalendarDayState.done]
          : const [
              CalendarDayState.done,
              CalendarDayState.missed,
              CalendarDayState.off,
              CalendarDayState.paused,
            ],
      hint: l10n.calendarTapHint,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.task, required this.controller});

  final Task task;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: TaskIconTile(
                kind: task.kind,
                iconKey: task.icon,
                size: 40,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                task.title,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (final line in _summary(context))
          Text(
            line,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }

  List<String> _summary(BuildContext context) {
    final l10n = context.l10n;
    final today = controller.today;
    final kind = task.kind.label(l10n);
    String date(Day day) => Dates.medium(context, day, today: today);
    String near(Day day) => (day - today).abs() <= 10
        ? '${Dates.relative(context, day, today: today)}، ${date(day)}'
        : date(day);

    final recurrence = task.recurrence;
    return [
      if (recurrence != null) ...[
        '$kind، ${_weekdays(context, recurrence)}',
        if (!task.window.isUnset)
          [
            if (task.window.storedStart case final at?)
              l10n.windowFrom(Dates.time(context, at)),
            if (task.window.storedEnd case final at?)
              l10n.windowUntil(Dates.time(context, at)),
          ].join(' '),
        ..._span(context, recurrence),
      ] else
        kind,
      if (task.kind == TaskKind.oneTime) ...[
        if (task.startDay case final day?) l10n.detailsStartDate(near(day)),
        if (task.dueDay case final day?) l10n.detailsDueDate(near(day)),
      ],
      if (task.kind == TaskKind.goal)
        l10n.detailsCreatedOn(date(Day.fromDateTime(task.createdAt))),
      if (task.completedAt case final at?)
        task.kind == TaskKind.goal
            ? l10n.detailsGoalCompletedOn(date(Day.fromDateTime(at)))
            : l10n.detailsCompletedOn(date(Day.fromDateTime(at))),
      if (task.isArchived) l10n.detailsArchived,
    ];
  }

  String _weekdays(BuildContext context, Recurrence recurrence) {
    final weekdays = recurrence.latest.weekdays;
    if (weekdays.isEveryDay) return context.l10n.editorEveryDay;
    final first = controller.settings.firstWeekday;
    return [
      for (var i = 0; i < 7; i++)
        if (weekdays.contains((first - 1 + i) % 7 + 1))
          Dates.weekdayName(context, (first - 1 + i) % 7 + 1),
    ].join('، ');
  }

  List<String> _span(BuildContext context, Recurrence recurrence) {
    final l10n = context.l10n;
    final today = controller.today;
    String when(Day day) => Dates.relative(context, day, today: today);
    final end = recurrence.latest.endDay;
    return [
      if (recurrence.startDay > today)
        l10n.detailsStartsOn(when(recurrence.startDay)),
      if (end != null)
        end < today ? l10n.recurrenceEnded : l10n.detailsEndsOn(when(end)),
      if (recurrence.isPaused(today)) l10n.paused,
    ];
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color ?? AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PracticeButton extends StatelessWidget {
  const _PracticeButton({required this.goal, required this.controller});

  final Task goal;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final practiced = controller.isDone(goal);
    final label = Text(
      practiced ? l10n.detailsPracticeRecorded : l10n.detailsPractice,
      textAlign: TextAlign.center,
    );
    void toggle() => controller.setPracticed(goal, !practiced);

    // Keeps wrapped labels off the edges with large text.
    const style = ButtonStyle(
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );

    return Semantics(
      toggled: practiced,
      child: practiced
          ? FilledButton.tonalIcon(
              style: style,
              onPressed: toggle,
              icon: const Icon(Icons.check_circle_rounded),
              // The undo word moves to its own line when space runs out.
              label: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                children: [
                  label,
                  Text(
                    l10n.undo,
                    style: const TextStyle(
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          : FilledButton.icon(
              style: style,
              onPressed: toggle,
              icon: const Icon(Icons.add_rounded),
              label: label,
            ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(color: AppColors.textSecondary),
    ),
  );
}

class _SubtaskRow extends StatelessWidget {
  const _SubtaskRow({
    super.key,
    required this.subtask,
    required this.onChanged,
  });

  final Subtask subtask;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final done = subtask.isDone;
    final toggle = onChanged == null ? null : () => onChanged!(!done);
    return InkWell(
      onTap: toggle,
      // The check carries the semantics of the whole row.
      excludeFromSemantics: true,
      child: Padding(
        // The check is centred in a touch target wider than its drawing.
        padding: const EdgeInsetsDirectional.only(
          start: AppSpacing.page - 14,
          end: AppSpacing.page,
        ),
        child: Row(
          children: [
            MarkControl(
              done: done,
              shape: MarkShape.box,
              size: 20,
              semanticLabel: subtask.title,
              onChanged: onChanged,
            ),
            Expanded(
              child: ExcludeSemantics(
                child: Text(
                  subtask.title,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: done ? AppColors.textTertiary : null,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: AppColors.textTertiary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet caption over a number.
class _Figure extends StatelessWidget {
  const _Figure({required this.caption, required this.value, this.suffix});

  final String caption;
  final int value;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(caption, style: theme.bodySmall),
          Text.rich(
            TextSpan(
              text: '$value',
              children: [
                if (suffix != null)
                  TextSpan(text: ' $suffix', style: theme.bodyLarge),
              ],
            ),
            style: theme.titleLarge,
          ),
        ],
      ),
    );
  }
}

class _Streaks extends StatelessWidget {
  const _Streaks({required this.task, required this.controller});

  final Task task;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final streak = controller.streakOf(task);
    return Wrap(
      spacing: 40,
      runSpacing: 12,
      children: [
        _Figure(
          caption: context.l10n.detailsCurrentStreak,
          value: streak.current,
          suffix: streak.current > 0 ? '🔥' : null,
        ),
        _Figure(caption: context.l10n.detailsBestStreak, value: streak.best),
      ],
    );
  }
}

class _Practice extends StatelessWidget {
  const _Practice({required this.goal, required this.controller});

  final Task goal;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context).textTheme;
    final today = controller.today;
    final days = controller.completionsOf(goal.id);
    final last = days.isEmpty ? null : Day(days.reduce(math.max));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.practicedDays(days.length), style: theme.titleMedium),
        if (last != null)
          Text(
            l10n.detailsLastPractice(l10n.daysAgo(today - last)),
            style: theme.bodySmall,
          ),
      ],
    );
  }
}
