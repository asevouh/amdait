import 'package:flutter/material.dart';

import '../../domain/day.dart';
import '../../domain/task.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../common/feedback.dart';
import '../common/formatting.dart';
import '../common/task_actions.dart';
import '../details/task_details_sheet.dart';
import '../common/panel.dart';

/// Finished and archived tasks, out of the way of the daily board.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final controller = AppScope.of(context);

    // [context] is the screen's: a row is gone once its task is restored or
    // deleted, but the undo message still needs somewhere to live.
    Future<void> restore(Task task) async {
      final undo = task.isArchived
          ? await controller.setArchived(task.id, false)
          : await controller.setDone(task, false);
      if (!context.mounted) return;
      showUndoMessage(context, l10n.libraryRestored(task.title), undo);
    }

    Widget list(
      List<Task> tasks, {
      required String emptyTitle,
      required String emptyHint,
      required IconData emptyIcon,
      required String Function(Task) date,
    }) {
      if (tasks.isEmpty) {
        return _Empty(icon: emptyIcon, title: emptyTitle, hint: emptyHint);
      }
      return ListView.builder(
        // Leaves the last row reachable above the undo message.
        padding: const EdgeInsets.only(top: 8, bottom: 96),
        itemCount: tasks.length,
        itemBuilder: (_, index) {
          final task = tasks[index];
          return _TaskRow(
            key: ValueKey(task.id),
            task: task,
            subtitle: '${task.kind.label(l10n)} · ${date(task)}',
            onTap: () => showTaskDetails(context, task.id),
            onRestore: () => restore(task),
            onDelete: () => TaskActions.delete(context, task),
          );
        },
      );
    }

    String format(DateTime time) => Dates.medium(
      context,
      Day.fromDateTime(time.toLocal()),
      today: controller.today,
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.libraryTitle),
          bottom: TabBar(
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: AppColors.divider,
            unselectedLabelColor: AppColors.textSecondary,
            labelStyle: Theme.of(context).textTheme.labelLarge,
            tabs: [
              Tab(text: l10n.libraryCompleted),
              Tab(text: l10n.libraryArchived),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            list(
              controller.completedTasks,
              emptyIcon: Icons.task_alt_rounded,
              emptyTitle: l10n.libraryEmptyCompleted,
              emptyHint: l10n.libraryEmptyCompletedHint,
              date: (task) =>
                  l10n.libraryCompletedOn(format(task.completedAt!)),
            ),
            list(
              controller.archivedTasks,
              emptyIcon: Icons.inventory_2_outlined,
              emptyTitle: l10n.libraryEmptyArchived,
              emptyHint: l10n.libraryEmptyArchivedHint,
              date: (task) => l10n.libraryArchivedOn(format(task.archivedAt!)),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    super.key,
    required this.task,
    required this.subtitle,
    required this.onTap,
    required this.onRestore,
    required this.onDelete,
  });

  final Task task;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Panel(
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 12, end: 8),
      horizontalTitleGap: 12,
      minTileHeight: 64,
      leading: TaskIconTile(kind: task.kind, iconKey: task.icon, size: 40),
      title: Text(task.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: context.l10n.libraryRestore,
            color: Theme.of(context).colorScheme.primary,
            icon: const Icon(Icons.replay_rounded),
            onPressed: onRestore,
          ),
          PopupMenuButton<void>(
            tooltip: context.l10n.libraryMore,
            icon: const Icon(Icons.more_vert_rounded),
            itemBuilder: (context) => [
              PopupMenuItem<void>(
                onTap: onDelete,
                child: Text(
                  context.l10n.libraryDelete,
                  style: const TextStyle(color: AppColors.coral),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, required this.hint});

  final IconData icon;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.textTertiary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
