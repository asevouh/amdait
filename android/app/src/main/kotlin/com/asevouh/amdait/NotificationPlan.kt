package com.asevouh.amdait

import java.time.Instant
import java.time.ZoneId

data class Snooze(val day: Long, val until: Long)

/** What is remembered about one task notification that was posted. */
data class ChildRecord(val day: Long, val postedAt: Long, val signature: String)

/** A completion made from a notification that can still be reverted there. */
data class NotificationUndo(val result: CompletionResult, val until: Long)

/** Pure rules of which task notifications exist. */
object NotificationPlan {
    const val MAX_CHILDREN = 20

    data class Snoozes(val pending: Map<Long, Snooze>, val expired: Set<Long>)

    data class Input(
        /** Tasks that may have a notification now, in the order of the app. */
        val open: List<TaskItem>,
        val today: Long,
        /** The daily summary is due now. */
        val morning: Boolean = false,
        val fired: Set<Long> = emptySet(),
        val expired: Set<Long> = emptySet(),
        val restored: Set<Long> = emptySet(),
        val snoozed: Set<Long> = emptySet(),
        /** Tasks showing a completion that can still be reverted. */
        val pendingDone: Set<Long> = emptySet(),
        val records: Map<Long, ChildRecord> = emptyMap(),
        /** Task notifications on screen. */
        val active: Set<Long> = emptySet(),
        val signatures: Map<Long, String> = emptyMap(),
    )

    data class Plan(
        val cancel: Set<Long>,
        /** Notifications to put on screen. */
        val post: List<Long>,
        /** Visible notifications whose content changed. */
        val update: List<Long>,
        /** Task notifications on screen afterwards, in order. */
        val shown: List<Long>,
        /** The one notification that makes a sound; the summary if [soundSummary]. */
        val soundChild: Long?,
        val soundSummary: Boolean,
    )

    fun openTasks(snapshot: Snapshot, now: Long, zone: ZoneId): List<TaskItem> {
        val settings = snapshot.settings
        val time = Instant.ofEpochMilli(now).atZone(zone)
        val minutes = time.hour * 60 + time.minute
        // A task with a start time announces itself, with or without the summary.
        val daily = snapshot.daily.filter {
            it.dueToday && !it.doneToday && it.windowAt(minutes) == WindowState.OPEN &&
                (settings.morningEnabled || it.windowStart != null)
        }
        val reached = snapshot.reminders
            .filter { it.moment(settings.dueMinutes, zone) <= now }
            .map { it.taskId }
            .toSet()
        return daily + snapshot.of(TaskKind.ONE_TIME).filter { it.id in reached }
    }

    /** Drops snoozes that no longer apply and separates those that ran out. */
    fun snoozes(
        stored: Map<Long, Snooze>,
        open: List<TaskItem>,
        today: Long,
        now: Long,
    ): Snoozes {
        val tasks = open.associateBy { it.id }
        val valid = stored.filter { (id, snooze) ->
            val task = tasks[id]
            task != null && (!task.kind.isDaily || snooze.day == today)
        }
        val (pending, expired) = valid.entries.partition { it.value.until > now }
        return Snoozes(
            pending.associate { it.key to it.value },
            expired.map { it.key }.toSet(),
        )
    }

    fun children(input: Input): Plan {
        val open = input.open.associateBy { it.id }
        val wanted = input.open.filter {
            it.id !in input.snoozed && (
                (input.morning && it.kind.isDaily) || it.id in input.fired ||
                    it.id in input.expired || it.id in input.restored
                )
        }.map { it.id }

        val cancel = (input.records.keys + input.active + input.restored).filter { id ->
            if (id in input.pendingDone || id in wanted) return@filter false
            val task = open[id]
            val yesterdays = task?.kind?.isDaily == true &&
                input.records[id].let { it != null && it.day != input.today }
            task == null || id in input.snoozed || yesterdays
        }.toSet()

        val survivors = input.open.map { it.id }.filter {
            it in input.active && it !in cancel && it !in wanted
        }
        val post = wanted.take(maxOf(MAX_CHILDREN - survivors.size, 0))
        val update = survivors.filter { input.records[it]?.signature != input.signatures[it] }
        val soundSummary = input.morning && post.any { open.getValue(it).kind.isDaily }
        val soundChild = if (soundSummary) {
            null
        } else {
            post.firstOrNull { it in input.fired || it in input.expired }
        }
        val visible = (survivors + post).toSet()
        return Plan(
            cancel = cancel,
            post = post,
            update = update,
            shown = input.open.map { it.id }.filter { it in visible },
            soundChild = soundChild,
            soundSummary = soundSummary,
        )
    }
}
