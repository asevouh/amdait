package com.example.amdait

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
                ACTION_COMPLETE -> complete(app, taskId, day, widgetId)
                ACTION_UNDO -> undo(app, widgetId)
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
        NativeState(context).undo = if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            null
        } else {
            NativeState.Undo(result, widgetId, System.currentTimeMillis())
        }
        return true
    }

    private fun undo(context: Context, widgetId: Int): Boolean {
        val state = NativeState(context)
        val undo = state.undo?.takeIf { it.widgetId == widgetId } ?: return false
        state.undo = null
        if (undo.result.day != LocalDate.now().toEpochDay()) return false
        return AmdaitStore.use(context) { it.undo(undo.result) } == true
    }

    companion object {
        const val ACTION_COMPLETE = "com.example.amdait.action.COMPLETE"
        const val ACTION_UNDO = "com.example.amdait.action.UNDO"
        const val ACTION_NEXT = "com.example.amdait.action.NEXT"
        const val EXTRA_TASK_ID = "task_id"
        const val EXTRA_DAY = "day"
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
        const val ACTION_WAKE = "com.example.amdait.alarm.WAKE"
        const val ACTION_MIDNIGHT = "com.example.amdait.alarm.MIDNIGHT"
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
