package com.asevouh.amdait

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import java.time.ZoneId
import java.util.concurrent.Executors

/**
 * Brings notifications, alarms and widgets in line with the database. All
 * native database work runs on one thread so that it never overlaps.
 */
object SyncCoordinator {
    private const val TAG = "SyncCoordinator"
    private val executor = Executors.newSingleThreadExecutor()
    private val main by lazy { Handler(Looper.getMainLooper()) }

    /** Runs [work] and then a sync; [onDone] is called on the main thread. */
    fun request(context: Context, work: (Context) -> Unit = {}, onDone: () -> Unit = {}) {
        val app = context.applicationContext
        executor.execute {
            try {
                work(app)
                sync(app)
            } catch (error: Exception) {
                Log.e(TAG, "Sync failed", error)
            } finally {
                main.post(onDone)
            }
        }
    }

    /** [request] that keeps the process of a broadcast alive until it finishes. */
    fun requestFrom(
        receiver: BroadcastReceiver,
        context: Context,
        work: (Context) -> Unit = {},
    ) {
        val pending = receiver.goAsync()
        request(context, work) { pending.finish() }
    }

    private fun sync(context: Context) {
        val now = System.currentTimeMillis()
        val zone = ZoneId.systemDefault()
        val snapshot = AmdaitStore.use(context) { it.snapshot() }
        if (snapshot != null) {
            TaskNotifications(context).apply(snapshot, now, zone)
        }
        scheduleAlarms(context, snapshot, now, zone)
        TasksWidgetProvider.updateAll(context, snapshot)
    }

    private fun scheduleAlarms(context: Context, snapshot: Snapshot?, now: Long, zone: ZoneId) {
        val alarms = context.getSystemService(AlarmManager::class.java)

        alarms.setWindow(
            AlarmManager.RTC,
            Scheduling.nextMidnight(now, zone),
            10 * 60 * 1000L,
            alarmIntent(context, AlarmReceiver.ACTION_MIDNIGHT),
        )

        // Without a readable database the pending alarm is left as it is.
        if (snapshot == null) return
        val wake = alarmIntent(context, AlarmReceiver.ACTION_WAKE)
        val settings = snapshot.settings
        // Time windows also change what a widget shows.
        val boundary = if (settings.notificationsEnabled || TasksWidgetProvider.isPlaced(context)) {
            Scheduling.nextOccurrence(now, zone, snapshot.windowBoundaries)
        } else {
            null
        }
        val reminder = if (!settings.notificationsEnabled) {
            null
        } else {
            Scheduling.nextAlarm(
                now,
                zone,
                settings.morningEnabled,
                settings.morningMinutes,
                snapshot.reminders,
                settings.dueMinutes,
                NativeState(context).snoozes.values.map { it.until },
            )
        }
        val next = listOfNotNull(reminder, boundary).minOrNull()
        if (next == null) {
            alarms.cancel(wake)
        } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, wake)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, wake)
        }
    }

    private fun alarmIntent(context: Context, action: String): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, AlarmReceiver::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
}
