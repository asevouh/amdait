package com.asevouh.amdait

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import java.time.LocalDate

/** Taps on notification actions and widget buttons. */
class ActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val taskId = intent.getLongExtra(EXTRA_TASK_ID, -1)
        val day = intent.getLongExtra(EXTRA_DAY, Long.MIN_VALUE)
        val widgetId = intent.getIntExtra(
            EXTRA_WIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        SyncCoordinator.requestFrom(this, context) { app ->
            val changed = when (action) {
                // The rows of a widget share one intent template and hence one action.
                ACTION_COMPLETE -> when {
                    intent.getBooleanExtra(EXTRA_REOPEN, false) -> reopen(app, taskId, day)
                    // A widget cannot show a dialog, so the row asks for a second tap.
                    intent.getBooleanExtra(EXTRA_CONFIRM, false) -> {
                        NativeState(app).askToConfirm(taskId)
                        false
                    }
                    else -> complete(app, taskId, day, widgetId)
                }
                ACTION_UNDO -> undo(app, widgetId)
                ACTION_UNDO_NOTIFICATION -> undoNotification(app, taskId)
                ACTION_SNOOZE -> {
                    snooze(app, taskId, day)
                    false
                }
                ACTION_NEXT -> {
                    val state = NativeState(app)
                    state.setWidgetIndex(widgetId, state.widgetIndex(widgetId) + 1)
                    false
                }
                else -> false
            }
            if (changed) FlutterBridge.notifyDataChanged()
        }
    }

    private fun complete(context: Context, taskId: Long, day: Long, widgetId: Int): Boolean {
        val today = LocalDate.now()
        // A button drawn on an earlier day must not record anything.
        if (day != today.toEpochDay()) return false
        val result = AmdaitStore.use(context) { it.complete(taskId, today) } ?: return false
        val state = NativeState(context)
        val now = System.currentTimeMillis()
        // Each origin keeps its own undo, so that neither discards the other's.
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            state.undos = state.undos + (taskId to NotificationUndo(result, now + UNDO_NOTICE_MILLIS))
        } else {
            state.undo = NativeState.Undo(result, widgetId, now)
        }
        return true
    }

    private fun reopen(context: Context, taskId: Long, day: Long): Boolean {
        val today = LocalDate.now()
        if (day != today.toEpochDay()) return false
        if (AmdaitStore.use(context) { it.reopen(taskId, today) } != true) return false
        val state = NativeState(context)
        // There is nothing left that these could take back.
        if (state.undo?.result?.taskId == taskId) state.undo = null
        state.undos = state.undos - taskId
        return true
    }

    private fun snooze(context: Context, taskId: Long, day: Long) {
        if (day != LocalDate.now().toEpochDay()) return
        val minutes = AmdaitStore.use(context) { it.snapshot().settings.snoozeMinutes } ?: return
        val until = System.currentTimeMillis() + minutes * 60_000L
        val state = NativeState(context)
        state.snoozes = state.snoozes + (taskId to Snooze(day, until))
    }

    private fun undoNotification(context: Context, taskId: Long): Boolean {
        val state = NativeState(context)
        val undo = state.undos[taskId] ?: return false
        state.undos = state.undos - taskId
        state.restored = state.restored + taskId
        if (undo.result.day != LocalDate.now().toEpochDay()) return false
        return AmdaitStore.use(context) { it.undo(undo.result) } == true
    }

    private fun undo(context: Context, widgetId: Int): Boolean {
        val state = NativeState(context)
        val undo = state.undo?.takeIf { it.widgetId == widgetId } ?: return false
        state.undo = null
        if (undo.result.day != LocalDate.now().toEpochDay()) return false
        return AmdaitStore.use(context) { it.undo(undo.result) } == true
    }

    companion object {
        const val ACTION_COMPLETE = "com.asevouh.amdait.action.COMPLETE"
        const val ACTION_UNDO = "com.asevouh.amdait.action.UNDO"
        const val ACTION_NEXT = "com.asevouh.amdait.action.NEXT"
        const val ACTION_UNDO_NOTIFICATION = "com.asevouh.amdait.action.UNDO_NOTIFICATION"
        const val ACTION_SNOOZE = "com.asevouh.amdait.action.SNOOZE"
        private const val UNDO_NOTICE_MILLIS = 6_000L
        const val EXTRA_TASK_ID = "task_id"
        const val EXTRA_DAY = "day"
        const val EXTRA_REOPEN = "reopen"
        const val EXTRA_CONFIRM = "confirm"
        const val EXTRA_WIDGET_ID = "widget_id"

        /** The data URI makes pending intents of different targets distinct. */
        private fun intent(context: Context, action: String, path: String) =
            Intent(context, ActionReceiver::class.java)
                .setAction(action)
                .setData(Uri.parse("amdait://action/$path"))

        private fun broadcast(context: Context, intent: Intent): PendingIntent =
            PendingIntent.getBroadcast(
                context, 0, intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )

        fun complete(
            context: Context,
            taskId: Long,
            day: Long,
            widgetId: Int = AppWidgetManager.INVALID_APPWIDGET_ID,
        ): PendingIntent = broadcast(
            context,
            intent(context, ACTION_COMPLETE, "complete/$widgetId/$taskId")
                .putExtra(EXTRA_TASK_ID, taskId)
                .putExtra(EXTRA_DAY, day)
                .putExtra(EXTRA_WIDGET_ID, widgetId),
        )

        fun snooze(context: Context, taskId: Long, day: Long): PendingIntent = broadcast(
            context,
            intent(context, ACTION_SNOOZE, "snooze/$taskId")
                .putExtra(EXTRA_TASK_ID, taskId)
                .putExtra(EXTRA_DAY, day),
        )

        fun undoNotification(context: Context, taskId: Long): PendingIntent = broadcast(
            context,
            intent(context, ACTION_UNDO_NOTIFICATION, "undo/$taskId").putExtra(EXTRA_TASK_ID, taskId),
        )

        fun widgetButton(context: Context, action: String, widgetId: Int): PendingIntent =
            broadcast(
                context,
                intent(context, action, "widget/$widgetId").putExtra(EXTRA_WIDGET_ID, widgetId),
            )

        /** Template of the list rows, which fill in the task and the day. */
        fun completeTemplate(context: Context, widgetId: Int): PendingIntent {
            // Filling in the extras requires a mutable intent; it is explicit, so this is safe.
            val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_MUTABLE
            } else {
                0
            }
            return PendingIntent.getBroadcast(
                context,
                0,
                intent(context, ACTION_COMPLETE, "row/$widgetId")
                    .putExtra(EXTRA_WIDGET_ID, widgetId),
                mutable or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
    }
}

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        SyncCoordinator.requestFrom(this, context)
    }

    companion object {
        const val ACTION_WAKE = "com.asevouh.amdait.alarm.WAKE"
        const val ACTION_MIDNIGHT = "com.asevouh.amdait.alarm.MIDNIGHT"
    }
}

/** Restores alarms after events that drop them or shift local time. */
class SystemReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED",
            -> SyncCoordinator.requestFrom(this, context)
        }
    }
}
