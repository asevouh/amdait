package com.asevouh.amdait

import java.time.LocalDate

/**
 * Mirror of lib/domain/recurrence.dart. Both implementations are checked
 * against test/fixtures/recurrence_cases.json; change them together.
 */
data class ScheduleRevision(
    val effectiveDay: Long,
    val weekdays: Int = EVERY_DAY,
    /** Inclusive; null repeats indefinitely. */
    val endDay: Long? = null,
) {
    companion object {
        const val EVERY_DAY = 0x7F
    }
}

/** [end] is inclusive; null while the pause is still open. */
data class Pause(val start: Long, val end: Long? = null)

class Recurrence(
    private val startDay: Long,
    revisions: List<ScheduleRevision>,
    private val pauses: List<Pause> = emptyList(),
) {
    private val revisions = revisions.sortedBy { it.effectiveDay }

    fun isDueOn(day: Long): Boolean = matches(day) && !isPaused(day)

    private fun isPaused(day: Long): Boolean =
        pauses.any { day >= it.start && (it.end == null || day <= it.end) }

    private fun matches(day: Long): Boolean {
        if (day < startDay) return false
        // Moving the start day back exposes days older than the first revision.
        val revision = revisions.lastOrNull { it.effectiveDay <= day }
            ?: revisions.firstOrNull()
            ?: return false
        if (revision.endDay != null && day > revision.endDay) return false
        // Bit 0 is Monday, matching DayOfWeek.value - 1.
        val bit = LocalDate.ofEpochDay(day).dayOfWeek.value - 1
        return revision.weekdays and (1 shl bit) != 0
    }
}
