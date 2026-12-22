import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/quote_book.dart';
import '../../domain/day_board.dart';
import '../../domain/settings.dart';
import '../../domain/task.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../common/enable_notifications.dart';
import '../common/feedback.dart';
import '../common/formatting.dart';
import '../common/task_actions.dart';
import '../details/task_details_sheet.dart';
import '../editor/task_editor_sheet.dart';
import '../settings/settings_screen.dart';
import 'home_header.dart';
import 'home_section.dart';
import 'section_header.dart';
import 'splash_icon_button.dart';
import 'task_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.quotes});

  final QuoteBook quotes;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _arranging = false;
  final Set<int> _expandedTasks = {};

  /// Order on screen that is kept for a moment after a change, so that a task
  /// does not jump away from under the finger that just completed it.
  final Map<HomeSection, List<int>> _heldOrder = {};
  Timer? _settleTimer;

  @override
  void dispose() {
    _settleTimer?.cancel();
    super.dispose();
  }

  List<Task> _tasksOf(HomeSection section, AppController controller) {
    final current = section.tasksIn(controller.board);
    final held = _heldOrder[section];
    if (held == null) return current;
    bool stillBelongs(Task? task) =>
        task != null && task.kind == section.kind && !task.isArchived;
    return [
      ...held.map(controller.taskById).where(stillBelongs).nonNulls,
      ...current.where((task) => !held.contains(task.id)),
    ];
  }

  void _holdOrder(
    AppController controller, {
    HomeSection? section,
    List<int>? order,
  }) {
    for (final each in HomeSection.values) {
      if (each.kind == null) continue;
      _heldOrder[each] = [
        for (final task in _tasksOf(each, controller)) task.id,
      ];
    }
    if (section != null) _heldOrder[section] = order!;
    _settleTimer?.cancel();
    _settleTimer = Timer(AppDurations.settle, () {
      if (mounted) setState(_heldOrder.clear);
    });
  }

  Future<void> _mark(Task task, bool done) async {
    final controller = AppScope.read(context);
    if (done && !await TaskActions.confirmWindow(context, task)) return;
    if (!mounted) return;
    _holdOrder(controller);
    if (task.kind == TaskKind.goal) {
      await controller.setPracticed(task, done);
      return;
    }
    final undo = await controller.setDone(task, done);
    // Tapping the mark again already reverts a plain daily task. A message is
    // only worth it when the task leaves the list or takes subtasks with it.
    final needsUndo =
        task.kind == TaskKind.oneTime ||
        task.hasSubtasks ||
        controller.settings.completedDisplay == CompletedDisplay.hidden;
    if (done && needsUndo && mounted) {
      showUndoMessage(context, context.l10n.taskDone(task.title), undo);
    }
  }

  void _finish(Task goal) {
    _holdOrder(AppScope.read(context));
    TaskActions.finish(context, goal);
  }

  void _markSubtask(Task task, Subtask subtask, bool done) {
    _holdOrder(AppScope.read(context));
    TaskActions.setSubtaskDone(context, task, subtask, done);
  }

  void _reorder(HomeSection section, List<Task> visible, int from, int to) {
    final controller = AppScope.read(context);
    final target = to > from ? to - 1 : to;
    if (target == from) return;
    final moved = visible[from];
    final order = [...visible]
      ..removeAt(from)
      ..insert(target, moved);
    setState(
      () => _holdOrder(
        controller,
        section: section,
        order: [for (final task in order) task.id],
      ),
    );
    final previous = target > 0 ? order[target - 1] : null;
    final next = target + 1 < order.length ? order[target + 1] : null;
    // Finished tasks may be displayed apart from their real position, so an
    // unfinished neighbour is the better reference.
    final useNext =
        previous == null ||
        (next != null &&
            controller.isDone(previous) != controller.isDone(moved));
    controller.moveTask(
      moved.id,
      after: useNext ? null : previous.id,
      before: useNext ? next!.id : null,
    );
  }

  void _add(TaskKind kind) => showTaskEditor(context, kind: kind);

  void _addFromMainButton() {
    final board = AppScope.read(context).board;
    final hasDailyTasks = board.dailyTotal > 0 || board.unscheduled.isNotEmpty;
    _add(hasDailyTasks ? TaskKind.oneTime : TaskKind.essential);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final l10n = context.l10n;
    final settings = controller.settings;
    final isFirstRun = !controller.hasTasks;
    final arranging = _arranging && !isFirstRun;

    return Scaffold(
      floatingActionButton: arranging
          ? FloatingActionButton.extended(
              onPressed: () => setState(() => _arranging = false),
              shape: const StadiumBorder(),
              icon: const Icon(Icons.check_rounded),
              label: Text(l10n.arrangeDone),
            )
          : FloatingActionButton(
              onPressed: _addFromMainButton,
              tooltip: l10n.editorNewTitle,
              child: const Icon(Icons.add_rounded, size: 28),
            ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: HomeHeader(
                    quote: settings.showQuotes
                        ? widget.quotes.quoteFor(controller.today)
                        : null,
                    actions: [
                      if (!isFirstRun)
                        SplashIconButton(
                          onPressed: () =>
                              setState(() => _arranging = !_arranging),
                          tooltip: arranging ? l10n.arrangeDone : l10n.arrange,
                          isSelected: arranging,
                          icon: Icons.swap_vert_rounded,
                          turns: 1 / 2,
                        ),
                      SplashIconButton(
                        icon: Icons.settings_rounded,
                        tooltip: l10n.settings,
                        turns: 1 / 3,
                        actAt: .5,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isFirstRun)
                  const SliverToBoxAdapter(child: _Welcome())
                else if (arranging)
                  SliverToBoxAdapter(child: _Hint(l10n.arrangeHint))
                else if (!settings.notificationsEnabled &&
                    !settings.reminderInviteDismissed &&
                    controller.board.dailyTotal > 0)
                  const SliverToBoxAdapter(child: _ReminderInvite()),
                const SliverPadding(padding: EdgeInsets.only(top: 14)),
                _buildPanel(
                  color: AppColors.surface,
                  slivers: [
                    SliverToBoxAdapter(
                      child: _DailyTitle(board: controller.board),
                    ),
                    for (final section in [
                      HomeSection.essential,
                      HomeSection.flexible,
                      HomeSection.unscheduled,
                    ])
                      ?_buildSection(
                        section,
                        controller,
                        arranging,
                        nested: true,
                      ),
                  ],
                ),
                _buildPanel(
                  color: _panelColor(AppColors.oneTime),
                  slivers: [
                    ?_buildSection(HomeSection.oneTime, controller, arranging),
                    ?_buildSection(HomeSection.upcoming, controller, arranging),
                  ],
                ),
                _buildPanel(
                  color: _panelColor(AppColors.goal),
                  slivers: [
                    ?_buildSection(HomeSection.goals, controller, arranging),
                  ],
                ),
                // Keeps the last row clear of the add button.
                SliverPadding(
                  padding: EdgeInsets.only(
                    bottom: 96 + MediaQuery.paddingOf(context).bottom,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Color _panelColor(Color hue) =>
      AppColors.tint(hue, AppColors.background, .15);

  /// One coloured area of the screen; sections in it belong together.
  Widget _buildPanel({required Color color, required List<Widget> slivers}) =>
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        sliver: DecoratedSliver(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppSpacing.panelRadius),
          ),
          sliver: SliverMainAxisGroup(slivers: slivers),
        ),
      );

  /// Null when the section has nothing to show.
  Widget? _buildSection(
    HomeSection section,
    AppController controller,
    bool arranging, {
    bool nested = false,
  }) {
    final l10n = context.l10n;
    final tasks = _tasksOf(section, controller);
    final kind = section.kind;
    if (kind == null && (tasks.isEmpty || arranging)) return null;

    final collapsed = section.isCollapsed(controller.settings);
    final doneCount = tasks.where(controller.isDone).length;
    final count = tasks.isEmpty
        ? null
        : section.isDaily
        ? '$doneCount/${tasks.length}'
        : section == HomeSection.oneTime
        ? '${tasks.length - doneCount}'
        : '${tasks.length}';

    final body = SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SectionHeader(
            title: section.title(l10n),
            kind: kind,
            nested: nested,
            count: count,
            collapsed: collapsed,
            onToggle: () => controller.updateSettings(section.toggle),
            onAdd: kind == null || arranging ? null : () => _add(kind),
            trailing:
                section == HomeSection.oneTime &&
                    arranging &&
                    !controller.settings.sortOneTimeByDue
                ? TextButton(
                    onPressed: () => controller.updateSettings(
                      (settings) => settings.copyWith(sortOneTimeByDue: true),
                    ),
                    child: Text(l10n.sortByDue),
                  )
                : null,
          ),
        ),
        if (!collapsed) ...[
          if (tasks.isEmpty)
            SliverToBoxAdapter(
              child: _EmptySection(
                hint: section.emptyHint(l10n),
                onTap: () => _add(kind!),
              ),
            )
          else if (kind == null)
            SliverList.builder(
              itemCount: tasks.length,
              itemBuilder: (context, index) =>
                  _buildTile(section, tasks[index], null),
            )
          else
            SliverReorderableList(
              itemCount: tasks.length,
              onReorder: (from, to) => _reorder(section, tasks, from, to),
              proxyDecorator: (child, _, _) =>
                  Material(type: MaterialType.transparency, child: child),
              itemBuilder: (context, index) =>
                  ReorderableDelayedDragStartListener(
                    key: ValueKey(tasks[index].id),
                    index: index,
                    child: _buildTile(
                      section,
                      tasks[index],
                      arranging
                          ? ReorderableDragStartListener(
                              index: index,
                              child: const SizedBox.square(
                                dimension: AppSpacing.touch,
                                child: Icon(Icons.drag_handle_rounded),
                              ),
                            )
                          : null,
                    ),
                  ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 2)),
        ],
      ],
    );

    if (kind == null) return body;
    final themed = Theme(data: AppTheme.ofKind(kind), child: body);
    if (!nested) return themed;
    // Sections that share a panel get an area each to stay easy to tell apart.
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(
          color: AppColors.tint(
            AppColors.ofKind(kind),
            AppColors.background,
            .2,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        sliver: themed,
      ),
    );
  }

  Widget _buildTile(HomeSection section, Task task, Widget? dragHandle) =>
      TaskTile(
        task: task,
        expanded: _expandedTasks.contains(task.id),
        dragHandle: dragHandle,
        onOpen: () => showTaskDetails(context, task.id),
        onMark: section == HomeSection.unscheduled
            ? null
            : (done) => _mark(task, done),
        onFinish: section == HomeSection.goals ? () => _finish(task) : null,
        onSubtaskMark: (subtask, done) => _markSubtask(task, subtask, done),
        onToggleExpanded: () => setState(() {
          if (!_expandedTasks.remove(task.id)) _expandedTasks.add(task.id);
        }),
      );
}

/// Heads the panel shared by both kinds of daily tasks.
class _DailyTitle extends StatelessWidget {
  const _DailyTitle({required this.board});

  final DayBoard board;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 10),
    child: Row(
      spacing: 8,
      children: [
        Flexible(
          child: Semantics(
            header: true,
            child: Text(
              context.l10n.sectionDaily,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        if (board.dailyTotal > 0)
          CountBadge('${board.dailyDone}/${board.dailyTotal}'),
      ],
    ),
  );
}

/// Explains an empty section and adds its first task when tapped.
class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.hint, required this.onTap});

  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      alignment: AlignmentDirectional.centerStart,
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Text(
        hint,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
      ),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.page,
      vertical: 4,
    ),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.page, 20, AppSpacing.page, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          context.l10n.welcomeTitle,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(
          context.l10n.welcomeBody,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    ),
  );
}

class _ReminderInvite extends StatelessWidget {
  const _ReminderInvite();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.page, 8, AppSpacing.page, 4),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 8, 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.reminderInviteTitle, style: text.titleSmall),
          const SizedBox(height: 4),
          Text(l10n.reminderInviteBody, style: text.bodySmall),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              children: [
                TextButton(
                  onPressed: () => AppScope.read(context).updateSettings(
                    (settings) =>
                        settings.copyWith(reminderInviteDismissed: true),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                  ),
                  child: Text(l10n.notNow),
                ),
                TextButton(
                  onPressed: () => enableNotifications(context),
                  child: Text(l10n.enable),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
