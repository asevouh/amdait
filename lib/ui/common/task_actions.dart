import 'package:flutter/material.dart';

import '../../domain/day_window.dart';
import '../../domain/task.dart';
import '../../domain/task_draft.dart';
import '../../state/app_controller.dart';
import '../editor/task_editor_sheet.dart';
import 'feedback.dart';
import 'formatting.dart';

/// Task operations offered from more than one place, each with its undo.
///
/// [context] must outlive the operation: pass the one of the screen, not the
/// one of a sheet that is about to close.
abstract final class TaskActions {
  static Future<void> delete(BuildContext context, Task task) async {
    final undo = await AppScope.read(context).deleteTask(task.id);
    if (!context.mounted) return;
    showUndoMessage(context, context.l10n.taskDeleted(task.title), undo);
  }

  static Future<void> archive(BuildContext context, Task task) async {
    final undo = await AppScope.read(context).setArchived(task.id, true);
    if (!context.mounted) return;
    showUndoMessage(context, context.l10n.taskArchived(task.title), undo);
  }

  /// Asks before a daily task is marked as done outside its time of day.
  /// Returns at once when it is that time.
  static Future<bool> confirmWindow(BuildContext context, Task task) async {
    final l10n = context.l10n;
    final state = AppScope.read(context).windowStateOf(task);
    if (state == WindowState.open) return true;
    final early = state == WindowState.before;
    final time = Dates.time(
      context,
      early ? task.window.start : task.window.end,
    );
    return confirm(
      context,
      title: early ? l10n.windowEarlyTitle : l10n.windowLateTitle,
      body: early
          ? l10n.windowEarlyBody(task.title, time)
          : l10n.windowLateBody(task.title, time),
      confirmLabel: l10n.windowConfirm,
      destructive: false,
    );
  }

  /// Finishes a one-time task or a goal.
  static Future<void> finish(BuildContext context, Task task) async {
    final undo = await AppScope.read(context).setDone(task, true);
    if (!context.mounted) return;
    showUndoMessage(context, context.l10n.taskDone(task.title), undo);
  }

  static Future<void> setSubtaskDone(
    BuildContext context,
    Task task,
    Subtask subtask,
    bool done,
  ) async {
    final controller = AppScope.read(context);
    // Ticking the last subtask completes the task itself.
    final completes = done && task.doneSubtasks == task.subtasks.length - 1;
    if (completes && !await confirmWindow(context, task)) return;
    await controller.setSubtaskDone(task, subtask, done);
    final updated = controller.taskById(task.id);
    if (!context.mounted || updated == null || !done) return;
    if (updated.kind == TaskKind.goal && updated.allSubtasksDone) {
      showMessage(
        context,
        context.l10n.goalStagesDone(task.title),
        action: SnackBarAction(
          label: context.l10n.finishGoal,
          onPressed: () {
            if (context.mounted) finish(context, updated);
          },
        ),
      );
    }
  }

  static Future<void> edit(BuildContext context, Task task) =>
      showTaskEditor(context, task: task);

  /// Opens the editor with a copy that is only created when saved.
  static Future<void> duplicate(BuildContext context, Task task) =>
      showTaskEditor(
        context,
        kind: task.kind,
        initialDraft: TaskDraft.fromTask(task).duplicated(),
      );
}
