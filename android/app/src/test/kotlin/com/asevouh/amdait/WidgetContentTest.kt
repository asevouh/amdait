package com.asevouh.amdait

import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetContentTest {
    private fun task(id: Long, done: Boolean, kind: TaskKind = TaskKind.ESSENTIAL) = TaskItem(
        id = id,
        kind = kind,
        title = "Task $id",
        position = id.toInt(),
        startDay = 0,
        dueDay = null,
        reminderDaysBefore = null,
        reminderMinutes = null,
        updatedAt = 0,
        dueToday = kind.isDaily,
        doneToday = done,
        doneSubtasks = 0,
        totalSubtasks = 0,
    )

    private fun content(tasks: List<TaskItem>, display: String? = null) = WidgetContent.of(
        Snapshot(
            LocalDate.of(2026, 6, 10),
            Settings(display?.let { mapOf("completed_display" to it) }.orEmpty()),
            tasks,
        ),
        TaskKind.entries.toSet(),
    )

    private val mixed = listOf(
        task(1, done = true),
        task(2, done = false),
        task(3, done = true, kind = TaskKind.FLEXIBLE),
        task(4, done = false, kind = TaskKind.ONE_TIME),
    )

    private fun WidgetContent.ids() = rows.map { it.id }

    @Test
    fun finishedTasksFollowTheOpenOnes() {
        val content = content(mixed)
        assertEquals(listOf(2L, 4L, 1L, 3L), content.ids())
        assertEquals(listOf(2L, 4L), content.remaining.map { it.id })
        assertEquals(2 to 4, content.done to content.total)
    }

    @Test
    fun theDisplaySettingOfTheAppApplies() {
        assertEquals(listOf(1L, 2L, 3L, 4L), content(mixed, "inPlace").ids())
        assertEquals(listOf(2L, 4L), content(mixed, "hidden").ids())
    }

    @Test
    fun aFinishedDayStillListsItsTasks() {
        val content = content(listOf(task(1, done = true)))
        assertTrue(content.allDone)
        assertEquals(listOf(1L), content.ids())
        assertFalse(content(emptyList()).allDone)
    }

    @Test
    fun tasksOutsideTheirWindowFollowAndKeepTheDayOpen() {
        val tasks = listOf(
            task(1, done = false).copy(windowEnd = 600),
            task(2, done = false).copy(windowStart = 960),
            task(3, done = false),
            task(4, done = true),
        )
        fun at(minutes: Int, list: List<TaskItem>) = WidgetContent.of(
            Snapshot(LocalDate.of(2026, 6, 10), Settings(emptyMap()), list, minutes),
            TaskKind.entries.toSet(),
        )
        val noon = at(720, tasks)
        assertEquals(listOf(3L, 2L, 1L, 4L), noon.ids())
        assertEquals(listOf(3L), noon.remaining.map { it.id })
        assertFalse(at(720, listOf(tasks[1], tasks[3])).allDone)
    }
}
