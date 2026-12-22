package com.asevouh.amdait

import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SchedulingTest {
    private val zone = ZoneId.of("Europe/Berlin")
    private val seven = 7 * 60
    private val nine = 9 * 60

    private fun at(text: String, zone: ZoneId = this.zone) =
        LocalDateTime.parse(text).atZone(zone).toInstant().toEpochMilli()

    private fun day(text: String) = LocalDate.parse(text).toEpochDay()

    private val yesterdayPosted = Scheduling.MorningState(day("2026-06-09"), seven, true)

    private fun morning(
        now: String,
        state: Scheduling.MorningState = yesterdayPosted,
        minutes: Int = seven,
        enabled: Boolean = true,
    ) = Scheduling.morning(at(now), zone, enabled, minutes, state)

    @Test
    fun postsOnceAtTheChosenTime() {
        assertFalse(morning("2026-06-10T06:59:00").post)
        val first = morning("2026-06-10T07:00:00")
        assertTrue(first.post)
        assertFalse(morning("2026-06-10T07:01:00", first.state).post)
    }

    @Test
    fun aLateBootStillPostsWithinFourHours() {
        assertTrue(morning("2026-06-10T10:59:00").post)
        val tooLate = morning("2026-06-10T11:00:00")
        assertFalse(tooLate.post)
        assertEquals(day("2026-06-10"), tooLate.state.postedDay)
    }

    @Test
    fun movingTheTimeIntoThePastDoesNotFire() {
        val before = morning("2026-06-10T06:00:00")
        val changed = morning("2026-06-10T08:00:00", before.state, minutes = 6 * 60 + 30)
        assertFalse(changed.post)
        assertEquals(day("2026-06-10"), changed.state.postedDay)
        assertTrue(morning("2026-06-11T06:30:00", changed.state, minutes = 6 * 60 + 30).post)
    }

    @Test
    fun movingTheTimeAheadStillFiresToday() {
        val changed = morning("2026-06-10T06:00:00", minutes = 8 * 60)
        assertFalse(changed.post)
        assertTrue(morning("2026-06-10T08:00:00", changed.state, minutes = 8 * 60).post)
    }

    @Test
    fun movingTheTimeAheadFiresEvenIfTheEarlierTimePassed() {
        val evening = 16 * 60 + 45
        // Switched on in the afternoon with the default time, which is over by then.
        val enabled = morning("2026-06-10T16:38:00", Scheduling.MorningState())
        assertFalse(enabled.post)
        val moved = morning("2026-06-10T16:39:00", enabled.state, minutes = evening)
        assertFalse(moved.post)
        val fired = morning("2026-06-10T16:45:00", moved.state, minutes = evening)
        assertTrue(fired.post)
        assertFalse(morning("2026-06-10T16:46:00", fired.state, minutes = evening).post)
    }

    @Test
    fun switchingOnAfterTheTimeDoesNotFire() {
        val off = morning("2026-06-10T08:00:00", enabled = false)
        assertFalse(morning("2026-06-10T08:05:00", off.state).post)
        assertFalse(morning("2026-06-10T08:05:00", Scheduling.MorningState()).post)
    }

    @Test
    fun aCorrectedClockDoesNotSilenceTheSummary() {
        val wrong = Scheduling.MorningState(day("2030-01-01"), seven, true)
        assertTrue(morning("2026-06-10T07:00:00", wrong).post)
    }

    private fun reminder(
        due: String,
        daysBefore: Int = 1,
        minutes: Int? = null,
        updated: String = "2026-06-01T00:00:00",
        id: Long = 1,
    ) = Scheduling.Reminder(id, day(due), daysBefore, minutes, at(updated))

    private fun fired(reminder: Scheduling.Reminder, since: String?, now: String) =
        Scheduling.firedReminders(listOf(reminder), since?.let { at(it) }, at(now), nine, zone)

    @Test
    fun aReminderFiresOnceInItsWindow() {
        val reminder = reminder("2026-06-11")
        val since = "2026-06-10T08:00:00"
        assertEquals(listOf(1L), fired(reminder, since, "2026-06-10T09:00:00"))
        assertEquals(emptyList<Long>(), fired(reminder, since, "2026-06-10T08:59:00"))
        assertEquals(emptyList<Long>(), fired(reminder, "2026-06-10T09:00:00", "2026-06-10T09:05:00"))
    }

    @Test
    fun nothingFiresOnTheFirstRunOrForAMomentBeforeTheLastEdit() {
        assertTrue(fired(reminder("2026-06-11"), null, "2026-06-10T10:00:00").isEmpty())
        val edited = reminder("2026-06-11", updated = "2026-06-10T09:30:00")
        assertTrue(fired(edited, "2026-06-10T08:00:00", "2026-06-10T10:00:00").isEmpty())
    }

    @Test
    fun anOwnReminderTimeReplacesTheDefault() {
        val reminder = reminder("2026-06-10", daysBefore = 0, minutes = 18 * 60)
        assertEquals(at("2026-06-10T18:00:00"), reminder.moment(nine, zone))
    }

    @Test
    fun theNextAlarmIsTheEarliestMoment() {
        val reminders = listOf(reminder("2026-06-10", daysBefore = 0, minutes = 6 * 60 + 30))
        val now = at("2026-06-10T06:00:00")
        assertEquals(
            at("2026-06-10T06:30:00"),
            Scheduling.nextAlarm(now, zone, true, seven, reminders, nine),
        )
        assertEquals(
            at("2026-06-10T07:00:00"),
            Scheduling.nextAlarm(now, zone, true, seven, emptyList(), nine),
        )
    }

    @Test
    fun aPassedMorningTimeMovesToTomorrow() {
        val now = at("2026-06-10T07:00:00")
        assertEquals(
            at("2026-06-11T07:00:00"),
            Scheduling.nextAlarm(now, zone, true, seven, emptyList(), nine),
        )
    }

    @Test
    fun noAlarmWithoutAnythingToWaitFor() {
        val past = listOf(reminder("2026-06-01"))
        assertNull(Scheduling.nextAlarm(at("2026-06-10T07:00:00"), zone, false, seven, past, nine))
    }

    @Test
    fun daylightSavingChangesKeepTheWallClockTime() {
        // Clocks jump from 02:00 to 03:00 on 2026-03-29.
        val spring = LocalDate.parse("2026-03-29")
        assertEquals(at("2026-03-29T03:30:00"), Scheduling.momentOf(spring, 2 * 60 + 30, zone))
        val next = Scheduling.nextAlarm(
            at("2026-03-28T08:00:00"), zone, true, seven, emptyList(), nine,
        )!!
        assertEquals(at("2026-03-29T07:00:00"), next)
        assertEquals(22 * 3_600_000L, next - at("2026-03-28T08:00:00"))
    }

    @Test
    fun midnightFollowsTheLocalDay() {
        assertEquals(
            at("2027-01-01T00:00:01"),
            Scheduling.nextMidnight(at("2026-12-31T23:59:00"), zone),
        )
    }

    @Test
    fun aCompletionSurvivesItsStoredForm() {
        val result = CompletionResult(3, TaskKind.ONE_TIME, day("2026-06-10"), 42, listOf(5, 6))
        assertEquals(result, CompletionResult.fromJson(result.toJson()))
    }

    @Test
    fun widgetCountsLeaveGoalsOut() {
        fun task(id: Long, kind: TaskKind, done: Boolean = false, start: Long? = null) = TaskItem(
            id, kind, "t$id", 0, start, null, null, null, 0, kind.isDaily, done, 0, 0,
        )
        val today = LocalDate.parse("2026-06-10")
        val snapshot = Snapshot(
            today,
            Settings(emptyMap()),
            listOf(
                task(1, TaskKind.ESSENTIAL, done = true),
                task(2, TaskKind.FLEXIBLE),
                task(3, TaskKind.ONE_TIME, start = today.toEpochDay() + 1),
                task(4, TaskKind.GOAL),
            ),
        )
        val content = WidgetContent.of(snapshot, TaskKind.entries.toSet())
        assertEquals(listOf(2L, 4L), content.remaining.map { it.id })
        assertEquals(1, content.done)
        assertEquals(2, content.total)
    }

    @Test
    fun theNextOccurrenceMayBeTomorrow() {
        val now = at("2026-06-10T17:00:00")
        assertEquals(
            at("2026-06-10T18:00:00"), Scheduling.nextOccurrence(now, zone, setOf(960, 1080)),
        )
        assertEquals(at("2026-06-11T16:00:00"), Scheduling.nextOccurrence(now, zone, setOf(960)))
        assertNull(Scheduling.nextOccurrence(now, zone, emptySet()))
    }
}
