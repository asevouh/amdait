package com.example.amdait

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import java.time.ZoneId

/** The morning summary and the due date reminders. */
class TaskNotifications(private val context: Context) {
    private val manager = context.getSystemService(NotificationManager::class.java)
    private val texts = context.arabic()
    private val state = NativeState(context)

    fun apply(snapshot: Snapshot, now: Long, zone: ZoneId) {
        val settings = snapshot.settings
        val morningEnabled = settings.notificationsEnabled && settings.morningEnabled
        val decision = Scheduling.morning(
            now, zone, morningEnabled, settings.morningMinutes, state.morning,
        )
        state.morning = decision.state

        if (!settings.notificationsEnabled) {
            manager.cancel(ID_MORNING)
            manager.cancel(ID_DUE)
            state.dueIds = emptyList()
            // Keeps reminders that passed while off from arriving all at once later.
            state.dueCheckedUntil = now
            return
        }
        createChannels()
        val channel = if (settings.notificationMode == "silent") CHANNEL_SILENT else CHANNEL_NORMAL
        val active = manager.activeNotifications.map { it.id }.toSet()
        applyMorning(snapshot, channel, morningEnabled, decision.post, ID_MORNING in active)
        applyDue(snapshot, channel, ID_DUE in active, now, zone)
    }

    private fun applyMorning(
        snapshot: Snapshot,
        channel: String,
        enabled: Boolean,
        postNow: Boolean,
        visible: Boolean,
    ) {
        val daily = snapshot.daily
        val remaining = daily.filterNot { it.doneToday }
        val today = snapshot.today.toEpochDay()
        when {
            !enabled -> manager.cancel(ID_MORNING)
            postNow && remaining.isNotEmpty() ->
                postMorning(channel, remaining, daily.size, today, alert = true)
            !visible -> Unit
            state.morningShownDay != today || daily.isEmpty() -> manager.cancel(ID_MORNING)
            remaining.isNotEmpty() ->
                postMorning(channel, remaining, daily.size, today, alert = false)
            !state.morningDoneShown -> {
                post(
                    ID_MORNING,
                    builder(channel)
                        .setContentTitle(texts.getString(R.string.notification_all_done))
                        .setOnlyAlertOnce(true)
                        .setTimeoutAfter(DONE_TIMEOUT_MILLIS),
                )
                state.morningDoneShown = true
            }
        }
    }

    private fun postMorning(
        channel: String,
        remaining: List<TaskItem>,
        total: Int,
        today: Long,
        alert: Boolean,
    ) {
        // The noun agrees with the total, so the total selects the plural form.
        val title = texts.resources.getQuantityString(
            R.plurals.notification_remaining, total, remaining.size.toString(), total.toString(),
        )
        postList(ID_MORNING, channel, title, remaining, remaining.map { it.title }, today, alert)
        state.morningShownDay = today
        state.morningDoneShown = false
    }

    private fun applyDue(
        snapshot: Snapshot,
        channel: String,
        visible: Boolean,
        now: Long,
        zone: ZoneId,
    ) {
        val fired = Scheduling.firedReminders(
            snapshot.reminders, state.dueCheckedUntil, now, snapshot.settings.dueMinutes, zone,
        )
        state.dueCheckedUntil = now
        val open = snapshot.of(TaskKind.ONE_TIME).filterNot { it.doneToday }
        val ids = (if (visible) state.dueIds else emptyList()) + fired
        val listed = open.filter { it.id in ids }

        if (listed.isEmpty()) {
            if (visible) manager.cancel(ID_DUE)
        } else if (visible || fired.isNotEmpty()) {
            val today = snapshot.today.toEpochDay()
            val lines = listed.map { task ->
                task.dueDay?.let {
                    texts.getString(
                        R.string.notification_due_line, task.title, texts.dueLabel(it, today),
                    )
                } ?: task.title
            }
            val title = texts.getString(R.string.notification_due_title)
            postList(ID_DUE, channel, title, listed, lines, today, alert = fired.isNotEmpty())
        }
        state.dueIds = listed.map { it.id }
    }

    private fun postList(
        id: Int,
        channel: String,
        title: String,
        tasks: List<TaskItem>,
        lines: List<String>,
        today: Long,
        alert: Boolean,
    ) {
        val style = Notification.InboxStyle()
        // The inbox style shows six lines at most, one of which may be the "more" line.
        val shown = if (lines.size > MAX_LINES) MAX_LINES - 1 else lines.size
        lines.take(shown).forEach { style.addLine(it) }
        if (lines.size > shown) {
            val more = lines.size - shown
            style.addLine(
                texts.resources.getQuantityString(R.plurals.notification_more, more, more.toString()),
            )
        }
        val builder = builder(channel)
            .setContentTitle(title)
            .setContentText(tasks.joinToString(texts.getString(R.string.list_separator)) { it.title })
            .setStyle(style)
            .setOnlyAlertOnce(!alert)
        for (task in tasks.take(MAX_ACTIONS)) {
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(context, R.drawable.ic_notification),
                    texts.getString(R.string.notification_action, shorten(task.title)),
                    ActionReceiver.complete(context, task.id, today),
                ).build(),
            )
        }
        post(id, builder)
    }

    private fun builder(channel: String): Notification.Builder =
        Notification.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(context.getColor(R.color.accent))
            .setCategory(Notification.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setShowWhen(false)
            .setContentIntent(
                PendingIntent.getActivity(
                    context,
                    0,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_IMMUTABLE,
                ),
            )

    private fun post(id: Int, builder: Notification.Builder) {
        if (manager.areNotificationsEnabled()) manager.notify(id, builder.build())
    }

    // Sound and vibration are fixed once a channel exists, hence one channel per mode.
    private fun createChannels() {
        val normal = NotificationChannel(
            CHANNEL_NORMAL,
            texts.getString(R.string.channel_normal),
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply { enableVibration(true) }
        val silent = NotificationChannel(
            CHANNEL_SILENT,
            texts.getString(R.string.channel_silent),
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            setSound(null, null)
            enableVibration(false)
        }
        manager.createNotificationChannels(listOf(normal, silent))
    }

    private fun shorten(title: String): String =
        if (title.length <= ACTION_TITLE_LENGTH) {
            title
        } else {
            title.take(ACTION_TITLE_LENGTH - 1).trimEnd() + "\u2026"
        }

    private companion object {
        const val CHANNEL_NORMAL = "reminders_normal_v1"
        const val CHANNEL_SILENT = "reminders_silent_v1"
        const val ID_MORNING = 1
        const val ID_DUE = 2
        const val MAX_LINES = 6
        const val MAX_ACTIONS = 3
        const val ACTION_TITLE_LENGTH = 16
        const val DONE_TIMEOUT_MILLIS = 8_000L
    }
}
