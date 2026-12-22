package com.asevouh.amdait

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import java.time.ZoneId

/** One notification per task, grouped under a summary. */
class TaskNotifications(private val context: Context) {
    private val manager = context.getSystemService(NotificationManager::class.java)
    private val texts = context.arabic()
    private val state = NativeState(context)
    private val icons = TaskIcons(context)

    fun apply(snapshot: Snapshot, now: Long, zone: ZoneId) {
        val settings = snapshot.settings
        val morningEnabled = settings.notificationsEnabled && settings.morningEnabled
        val morning = Scheduling.morning(
            now, zone, morningEnabled, settings.morningMinutes, state.morning,
        )
        state.morning = morning.state
        manager.cancel(ID_LEGACY_DUE)

        val visible = manager.activeNotifications
        val active = visible.filter { it.tag == TAG_TASK }.map { it.id.toLong() }.toSet()
        if (!settings.notificationsEnabled) {
            (state.children.keys + active).forEach(::cancelChild)
            cancelSummary()
            state.clearNotifications()
            // Keeps reminders that passed while off from arriving all at once later.
            state.dueCheckedUntil = now
            return
        }
        createChannels()
        val channel = if (settings.notificationMode == "silent") CHANNEL_SILENT else CHANNEL_NORMAL

        val today = snapshot.today.toEpochDay()
        val fired = Scheduling.firedReminders(
            snapshot.reminders + snapshot.starts, state.dueCheckedUntil, now,
            settings.dueMinutes, zone,
        )
        state.dueCheckedUntil = now
        val open = NotificationPlan.openTasks(snapshot, now, zone)
        val snoozes = NotificationPlan.snoozes(state.snoozes, open, today, now)
        val undos = state.undos.filterValues { it.until > now && it.result.day == today }
        val records = state.children.toMutableMap()

        val order = (
            snapshot.of(TaskKind.ESSENTIAL) + snapshot.of(TaskKind.FLEXIBLE) +
                snapshot.of(TaskKind.ONE_TIME)
            ).mapIndexed { index, task -> task.id to "%05d".format(java.util.Locale.ROOT, index) }
            .toMap()
        val signatures = open.associate {
            it.id to listOf(
                it.title, childText(it, today), it.kind.dbName, icons.codePoint(it),
                order[it.id], today,
            ).joinToString("\u0001")
        }
        val plan = NotificationPlan.children(
            NotificationPlan.Input(
                open = open,
                today = today,
                morning = morning.post,
                fired = fired.toSet(),
                expired = snoozes.expired,
                restored = state.restored,
                snoozed = snoozes.pending.keys,
                pendingDone = undos.keys,
                records = records,
                active = active,
                signatures = signatures,
            ),
        )

        plan.cancel.forEach {
            cancelChild(it)
            records.remove(it)
        }
        val tasks = snapshot.tasks.associateBy { it.id }
        for (id in plan.post + plan.update) {
            val task = tasks.getValue(id)
            val alerting = id == plan.soundChild || (plan.soundSummary && task.kind.isDaily)
            val postedAt = records[id]?.postedAt?.takeUnless { alerting } ?: now
            postChild(channel, task, today, order.getValue(id), postedAt, id == plan.soundChild)
            records[id] = ChildRecord(today, postedAt, signatures.getValue(id))
        }

        val allDone = snapshot.daily.all { it.doneToday }
        for ((id, undo) in undos) {
            val task = tasks[id] ?: continue
            val signature = "done:${undo.result.completedAt}"
            if (records[id]?.signature == signature) continue
            val postedAt = records[id]?.postedAt ?: now
            postDone(channel, task, allDone && task.kind.isDaily, undo.until - now, postedAt)
            records[id] = ChildRecord(today, postedAt, signature)
        }

        postSummary(
            channel,
            snapshot,
            plan.shown.map { tasks.getValue(it) },
            undos.mapNotNull { (id, undo) -> tasks[id]?.let { it to undo.until } },
            plan.soundSummary,
            visible.any { it.tag == null && it.id == ID_SUMMARY },
            now,
        )

        state.children = records
        state.snoozes = snoozes.pending
        state.undos = undos
        state.restored = emptySet()
    }

    private fun postChild(
        channel: String,
        task: TaskItem,
        today: Long,
        sortKey: String,
        postedAt: Long,
        sound: Boolean,
    ) {
        val builder = child(channel, task, postedAt)
            .setContentTitle(task.title)
            .setContentText(childText(task, today))
            .setSortKey(sortKey)
            .setOnlyAlertOnce(!sound)
            .setGroupAlertBehavior(
                if (sound) Notification.GROUP_ALERT_CHILDREN else Notification.GROUP_ALERT_SUMMARY,
            )
            // Replaces the short timeout of a completion notice posted under the same id.
            .setTimeoutAfter(LONG_TIMEOUT_MILLIS)
            .addAction(
                action(R.string.notification_complete, ActionReceiver.complete(context, task.id, today)),
            )
            .addAction(
                action(R.string.notification_snooze, ActionReceiver.snooze(context, task.id, today)),
            )
        notify(TAG_TASK, task.id.toInt(), builder)
    }

    private fun postDone(
        channel: String,
        task: TaskItem,
        allDone: Boolean,
        timeout: Long,
        postedAt: Long,
    ) {
        val title = if (allDone) {
            texts.getString(R.string.notification_all_done)
        } else {
            texts.getString(R.string.notification_done, task.title)
        }
        val builder = child(channel, task, postedAt)
            .setContentTitle(title)
            .setOnlyAlertOnce(true)
            .setGroupAlertBehavior(Notification.GROUP_ALERT_SUMMARY)
            .setTimeoutAfter(timeout)
            .addAction(
                action(R.string.notification_undo, ActionReceiver.undoNotification(context, task.id)),
            )
        notify(TAG_TASK, task.id.toInt(), builder)
    }

    private fun child(channel: String, task: TaskItem, postedAt: Long): Notification.Builder =
        builder(channel)
            .setColor(context.getColor(TaskIcons.color(task.kind)))
            .setShowWhen(true)
            .setWhen(postedAt)
            .apply { icons.bitmap(task, TaskIcons.LARGE_PX)?.let { setLargeIcon(it) } }

    private fun childText(task: TaskItem, today: Long): String = when {
        !task.kind.isDaily -> task.dueDay?.let { texts.dueLabel(it, today) }.orEmpty()
        task.windowEnd != null ->
            texts.getString(R.string.window_until, texts.timeLabel(task.windowEnd))
        task.totalSubtasks > 0 -> "${task.doneSubtasks}/${task.totalSubtasks}"
        task.kind == TaskKind.ESSENTIAL -> texts.getString(R.string.notification_kind_essential)
        else -> texts.getString(R.string.notification_kind_flexible)
    }

    private fun postSummary(
        channel: String,
        snapshot: Snapshot,
        shown: List<TaskItem>,
        done: List<Pair<TaskItem, Long>>,
        sound: Boolean,
        visible: Boolean,
        now: Long,
    ) {
        if (shown.isEmpty() && done.isEmpty()) {
            cancelSummary()
            return
        }
        val daily = snapshot.daily
        val remaining = daily.count { !it.doneToday }
        val title = when {
            (shown + done.map { it.first }).none { it.kind.isDaily } ->
                texts.getString(R.string.notification_due_title)
            remaining == 0 -> texts.getString(R.string.notification_all_done)
            // The noun agrees with the total, so the total selects the plural form.
            else -> texts.resources.getQuantityString(
                R.plurals.notification_remaining,
                daily.size, remaining.toString(), daily.size.toString(),
            )
        }
        val lines = shown.map { it.title }
        // Cancelling a summary takes its children with it, so one that only holds
        // completion notices has to leave together with the last of them.
        val until = if (shown.isEmpty()) done.maxOf { it.second } else null
        val signature = (listOf(title, until, snapshot.today) + lines).joinToString("\u0001")
        if (!sound && visible && signature == state.summarySignature) return

        val style = Notification.InboxStyle()
        // The inbox style shows six lines at most, one of which may be the "more" line.
        val count = if (lines.size > MAX_LINES) MAX_LINES - 1 else lines.size
        lines.take(count).forEach { style.addLine(it) }
        if (lines.size > count) {
            val more = lines.size - count
            style.addLine(
                texts.resources.getQuantityString(R.plurals.notification_more, more, more.toString()),
            )
        }
        val builder = builder(channel)
            .setContentTitle(title)
            .setStyle(style)
            .setColor(context.getColor(R.color.accent))
            .setShowWhen(false)
            .setGroupSummary(true)
            .setOnlyAlertOnce(!sound)
            .setGroupAlertBehavior(
                if (sound) Notification.GROUP_ALERT_SUMMARY else Notification.GROUP_ALERT_CHILDREN,
            )
            .setTimeoutAfter(until?.let { it - now } ?: LONG_TIMEOUT_MILLIS)
        notify(null, ID_SUMMARY, builder)
        state.summarySignature = signature
    }

    private fun builder(channel: String): Notification.Builder =
        Notification.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_notification)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setGroup(GROUP)
            .setAutoCancel(true)
            .setContentIntent(
                PendingIntent.getActivity(
                    context,
                    0,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_IMMUTABLE,
                ),
            )

    private fun action(label: Int, intent: PendingIntent): Notification.Action =
        Notification.Action.Builder(
            Icon.createWithResource(context, R.drawable.ic_notification),
            texts.getString(label),
            intent,
        ).build()

    private fun notify(tag: String?, id: Int, builder: Notification.Builder) {
        if (manager.areNotificationsEnabled()) manager.notify(tag, id, builder.build())
    }

    private fun cancelChild(taskId: Long) = manager.cancel(TAG_TASK, taskId.toInt())

    private fun cancelSummary() {
        manager.cancel(ID_SUMMARY)
        state.summarySignature = null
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

    private companion object {
        const val CHANNEL_NORMAL = "reminders_normal_v1"
        const val CHANNEL_SILENT = "reminders_silent_v1"
        const val GROUP = "com.asevouh.amdait.TASKS"
        const val TAG_TASK = "task"
        const val ID_SUMMARY = 1
        const val ID_LEGACY_DUE = 2
        const val MAX_LINES = 6
        const val LONG_TIMEOUT_MILLIS = 7 * 24 * 60 * 60 * 1000L
    }
}
