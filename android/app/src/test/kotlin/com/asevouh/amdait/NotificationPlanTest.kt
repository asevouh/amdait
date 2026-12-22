package com.asevouh.amdait

import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class NotificationPlanTest {
    private val zone = ZoneId.of("Europe/Berlin")
    private val today = LocalDate.parse("2026-06-10")
    private val day = today.toEpochDay()

    private fun at(text: String) =
        LocalDateTime.parse(text).atZone(zone).toInstant().toEpochMilli()

    private fun daily(id: Long, done: Boolean = false, dueToday: Boolean = true) = TaskItem(
        id, TaskKind.ESSENTIAL, "t$id", 0, 0, null, null, null, 0, dueToday, done, 0, 0,
    )

    private fun oneTime(id: Long, due: String) = TaskItem(
        id, TaskKind.ONE_TIME, "t$id", 0, null, LocalDate.parse(due).toEpochDay(), 0, null, 0,
        false, false, 0, 0,
    )

    private fun record(recordDay: Long = day, signature: String = "a") =
        ChildRecord(recordDay, 0, signature)

    private fun plan(
        open: List<TaskItem>,
        morning: Boolean = false,
        fired: Set<Long> = emptySet(),
        expired: Set<Long> = emptySet(),
        restored: Set<Long> = emptySet(),
        snoozed: Set<Long> = emptySet(),
        pendingDone: Set<Long> = emptySet(),
        records: Map<Long, ChildRecord> = emptyMap(),
        active: Set<Long> = emptySet(),
    ) = NotificationPlan.children(
        NotificationPlan.Input(
            open, day, morning, fired, expired, restored, snoozed, pendingDone, records, active,
            open.associate { it.id to "a" },
        ),
    )

    @Test
    fun openTasksAreUnfinishedDailyOnesAndReachedReminders() {
        val snapshot = Snapshot(
            today,
            Settings(emptyMap()),
            listOf(
                daily(1),
                daily(2, done = true),
                daily(3, dueToday = false),
                oneTime(4, "2026-06-10"),
                oneTime(5, "2026-06-11"),
            ),
        )
        val open = NotificationPlan.openTasks(snapshot, at("2026-06-10T10:00:00"), zone)
        assertEquals(listOf(1L, 4L), open.map { it.id })
        val muted = snapshot.copy(settings = Settings(mapOf("morning_enabled" to "0")))
        assertEquals(
            listOf(4L),
            NotificationPlan.openTasks(muted, at("2026-06-10T10:00:00"), zone).map { it.id },
        )
    }

    @Test
    fun theMorningPostsAllUnsnoozedDailyTasksWithOneSound() {
        val result = plan(listOf(daily(1), daily(2), daily(3)), morning = true, snoozed = setOf(2))
        assertEquals(listOf(1L, 3L), result.post)
        assertTrue(result.soundSummary)
        assertNull(result.soundChild)
    }

    @Test
    fun aReminderAlertsByItself() {
        val result = plan(listOf(oneTime(4, "2026-06-10"), oneTime(5, "2026-06-10")), fired = setOf(4, 5))
        assertEquals(listOf(4L, 5L), result.post)
        assertEquals(4L, result.soundChild)
        assertEquals(false, result.soundSummary)
    }

    @Test
    fun aSyncNeverResurrectsADismissedNotification() {
        val result = plan(listOf(daily(1)), records = mapOf(1L to record()))
        assertTrue(result.post.isEmpty())
        assertTrue(result.update.isEmpty())
        assertTrue(result.shown.isEmpty())
    }

    @Test
    fun onlyChangedVisibleNotificationsAreUpdated() {
        val result = plan(
            listOf(daily(1), daily(2)),
            records = mapOf(1L to record(), 2L to record(signature = "old")),
            active = setOf(1, 2),
        )
        assertEquals(listOf(2L), result.update)
        assertEquals(listOf(1L, 2L), result.shown)
        assertNull(result.soundChild)
    }

    @Test
    fun finishedSnoozedAndYesterdaysNotificationsAreCancelled() {
        val result = plan(
            listOf(daily(1), daily(2), oneTime(3, "2026-06-09")),
            snoozed = setOf(2),
            records = mapOf(
                1L to record(day - 1), 2L to record(), 3L to record(day - 1), 9L to record(),
            ),
            active = setOf(1, 2, 3, 9),
        )
        assertEquals(setOf(1L, 2L, 9L), result.cancel)
        assertEquals(listOf(3L), result.shown)
    }

    @Test
    fun aPendingCompletionNoticeIsLeftAlone() {
        val result = plan(
            emptyList(), pendingDone = setOf(1), records = mapOf(1L to record()), active = setOf(1),
        )
        assertTrue(result.cancel.isEmpty())
    }

    @Test
    fun undoBringsTheTaskBackSilentlyOrRemovesTheNotice() {
        val back = plan(listOf(daily(1)), restored = setOf(1), records = mapOf(1L to record()))
        assertEquals(listOf(1L), back.post)
        assertNull(back.soundChild)
        assertEquals(false, back.soundSummary)
        assertEquals(setOf(1L), plan(emptyList(), restored = setOf(1)).cancel)
    }

    @Test
    fun theNumberOfNotificationsIsBounded() {
        val result = plan((1L..30L).map { daily(it) }, morning = true)
        assertEquals(NotificationPlan.MAX_CHILDREN, result.post.size)
    }

    @Test
    fun snoozesExpireAndAreDroppedWhenTheyNoLongerApply() {
        val now = at("2026-06-10T10:00:00")
        val result = NotificationPlan.snoozes(
            mapOf(
                1L to Snooze(day, now + 1),
                2L to Snooze(day, now),
                3L to Snooze(day - 1, now),
                4L to Snooze(day - 1, now),
                5L to Snooze(day, now + 1),
            ),
            listOf(daily(1), daily(2), daily(3), oneTime(4, "2026-06-09")),
            day,
            now,
        )
        assertEquals(setOf(1L), result.pending.keys)
        assertEquals(setOf(2L, 4L), result.expired)
    }

    @Test
    fun aSnoozeWakesTheAlarm() {
        val now = at("2026-06-10T10:00:00")
        assertEquals(
            now + 5,
            Scheduling.nextAlarm(now, zone, true, 7 * 60, emptyList(), 9 * 60, listOf(now, now + 5)),
        )
    }

    @Test
    fun snoozeLengthFallsBackToAnHour() {
        fun minutes(value: String) = Settings(mapOf("snooze_minutes" to value)).snoozeMinutes
        assertEquals(60, Settings(emptyMap()).snoozeMinutes)
        assertEquals(5, minutes("5"))
        assertEquals(60, minutes("721"))
    }

    @Test
    fun iconsFallBackToTheDefaultOfTheKind() {
        val catalog = mapOf("book" to 1, "default:oneTime" to 2)
        assertEquals(1, TaskIcons.codePoint(catalog, "book", TaskKind.ONE_TIME))
        assertEquals(2, TaskIcons.codePoint(catalog, "gone", TaskKind.ONE_TIME))
        assertNull(TaskIcons.codePoint(catalog, null, TaskKind.GOAL))
    }

    @Test
    fun widgetPartsFollowTheSize() {
        assertEquals(WidgetSpec(list = false, narrow = true, tall = false), WidgetSpec.of(110, 40))
        assertEquals(WidgetSpec(list = true, narrow = false, tall = true), WidgetSpec.of(250, 110))
    }

    @Test
    fun aTimedTaskIsOpenOnlyInItsWindow() {
        val timed = daily(7).copy(windowStart = 16 * 60, windowEnd = 18 * 60)
        fun open(time: String, morning: String = "1") = NotificationPlan.openTasks(
            Snapshot(today, Settings(mapOf("morning_enabled" to morning)), listOf(daily(1), timed)),
            at("2026-06-10T$time"), zone,
        ).map { it.id }
        assertEquals(listOf(1L), open("15:59:00"))
        assertEquals(listOf(1L, 7L), open("16:00:00"))
        assertEquals(listOf(1L), open("18:00:00"))
        // Its own start does not depend on the morning summary.
        assertEquals(listOf(7L), open("16:00:00", morning = "0"))
    }

    @Test
    fun theStartOfAWindowFiresOnce() {
        val timed = daily(7).copy(windowStart = 16 * 60)
        val starts = Snapshot(
            today, Settings(emptyMap()), listOf(timed, daily(8).copy(doneToday = true, windowStart = 960)),
        ).starts
        fun fired(from: String, to: String) =
            Scheduling.firedReminders(starts, at("2026-06-10T$from"), at("2026-06-10T$to"), 540, zone)
        assertEquals(listOf(7L), fired("15:00:00", "16:00:00"))
        assertEquals(emptyList<Long>(), fired("16:00:00", "16:05:00"))
    }
}
