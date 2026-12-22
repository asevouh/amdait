package com.asevouh.amdait

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** Pure time rules of notifications and alarms. All instants are epoch milliseconds. */
object Scheduling {
    const val MORNING_GRACE_MILLIS = 4 * 60 * 60 * 1000L

    data class MorningState(
        val postedDay: Long? = null,
        val lastMinutes: Int? = null,
        val lastEnabled: Boolean = false,
    )

    data class MorningDecision(val post: Boolean, val state: MorningState)

    /** A reminder of one open one-time task. */
    data class Reminder(
        val taskId: Long,
        val dueDay: Long,
        val daysBefore: Int,
        /** Null uses the default time of the settings. */
        val minutes: Int?,
        val updatedAt: Long,
    ) {
        fun moment(defaultMinutes: Int, zone: ZoneId): Long = momentOf(
            LocalDate.ofEpochDay(dueDay - daysBefore),
            minutes ?: defaultMinutes,
            zone,
        )
    }

    /** A wall-clock time skipped by a DST jump resolves to the time after the gap. */
    fun momentOf(day: LocalDate, minutes: Int, zone: ZoneId): Long =
        day.atTime(minutes / 60, minutes % 60).atZone(zone).toInstant().toEpochMilli()

    private fun dayOf(instant: Long, zone: ZoneId): LocalDate =
        Instant.ofEpochMilli(instant).atZone(zone).toLocalDate()

    fun morning(
        now: Long,
        zone: ZoneId,
        enabled: Boolean,
        minutes: Int,
        state: MorningState,
    ): MorningDecision {
        val today = dayOf(now, zone)
        val time = momentOf(today, minutes, zone)
        // Moving the summary to a later time today asks for it again, even if the
        // earlier time already passed.
        val movedAhead = state.lastMinutes != minutes && now < time
        var postedDay = if (movedAhead) null else state.postedDay
        var post = false
        if (enabled && now >= time) {
            // Changing the settings must never fire a summary by itself.
            val changed = !state.lastEnabled || state.lastMinutes != minutes
            // A day far in the future comes from a clock that was wrong and has been fixed.
            val handled = postedDay != null &&
                postedDay >= today.toEpochDay() && postedDay <= today.toEpochDay() + 1
            if (!handled) {
                post = !changed && now - time < MORNING_GRACE_MILLIS
                postedDay = today.toEpochDay()
            }
        }
        return MorningDecision(post, MorningState(postedDay, minutes, enabled))
    }

    /** Tasks whose reminder moment passed since the last check. */
    fun firedReminders(
        reminders: List<Reminder>,
        checkedUntil: Long?,
        now: Long,
        defaultMinutes: Int,
        zone: ZoneId,
    ): List<Long> {
        if (checkedUntil == null) return emptyList()
        return reminders.filter {
            val moment = it.moment(defaultMinutes, zone)
            moment > checkedUntil && moment <= now && moment > it.updatedAt
        }.map { it.taskId }
    }

    /** The next moment the app has to wake up, or null when there is none. */
    fun nextAlarm(
        now: Long,
        zone: ZoneId,
        morningEnabled: Boolean,
        morningMinutes: Int,
        reminders: List<Reminder>,
        defaultMinutes: Int,
        snoozes: List<Long> = emptyList(),
    ): Long? {
        val moments = (reminders.map { it.moment(defaultMinutes, zone) } + snoozes)
            .filter { it > now }
            .toMutableList()
        if (morningEnabled) {
            val today = dayOf(now, zone)
            val todayTime = momentOf(today, morningMinutes, zone)
            moments += if (todayTime > now) {
                todayTime
            } else {
                momentOf(today.plusDays(1), morningMinutes, zone)
            }
        }
        return moments.minOrNull()
    }

    /** The next occurrence of any of the times of day [minutes], or null without any. */
    fun nextOccurrence(now: Long, zone: ZoneId, minutes: Set<Int>): Long? {
        val today = dayOf(now, zone)
        return minutes.map {
            val moment = momentOf(today, it, zone)
            if (moment > now) moment else momentOf(today.plusDays(1), it, zone)
        }.minOrNull()
    }

    /** Shortly after the next local midnight. */
    fun nextMidnight(now: Long, zone: ZoneId): Long =
        dayOf(now, zone).plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli() + 1000
}
