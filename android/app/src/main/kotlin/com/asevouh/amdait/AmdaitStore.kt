package com.asevouh.amdait

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import org.json.JSONArray
import org.json.JSONObject

enum class TaskKind(val dbName: String) {
    ESSENTIAL("essential"),
    FLEXIBLE("flexible"),
    ONE_TIME("oneTime"),
    GOAL("goal");

    val isDaily get() = this == ESSENTIAL || this == FLEXIBLE

    companion object {
        fun of(name: String) = entries.first { it.dbName == name }
    }
}

data class TaskItem(
    val id: Long,
    val kind: TaskKind,
    val title: String,
    val position: Int,
    val startDay: Long?,
    val dueDay: Long?,
    val reminderDaysBefore: Int?,
    val reminderMinutes: Int?,
    val updatedAt: Long,
    /** Scheduled on the day of the snapshot; only meaningful for daily tasks. */
    val dueToday: Boolean,
    /** Logged today, or for a one-time task finished today. */
    val doneToday: Boolean,
    val doneSubtasks: Int,
    val totalSubtasks: Int,
    /** Key in the icon catalog; null uses the default of the kind. */
    val icon: String? = null,
    /** Time of day of a daily task in minutes; null is the start or end of the day. */
    val windowStart: Int? = null,
    val windowEnd: Int? = null,
) {
    /** The rule of DayWindow.stateAt in lib/domain/day_window.dart. */
    fun windowAt(minutes: Int) = when {
        windowStart != null && minutes < windowStart -> WindowState.BEFORE
        windowEnd != null && minutes >= windowEnd -> WindowState.AFTER
        else -> WindowState.OPEN
    }
}

enum class WindowState { BEFORE, OPEN, AFTER }

/** The stored settings; a missing key means the default of lib/domain/settings.dart. */
class Settings(private val values: Map<String, String>) {
    val notificationMode get() = values["notification_mode"] ?: "off"
    val notificationsEnabled get() = notificationMode == "normal" || notificationMode == "silent"
    val morningEnabled get() = values["morning_enabled"] != "0"
    val morningMinutes get() = minutes("morning_minutes", 7 * 60)
    val dueMinutes get() = minutes("due_minutes", 9 * 60)
    val sortOneTimeByDue get() = values["sort_one_time_by_due"] != "0"

    val completedDisplay get() = values["completed_display"] ?: "bottom"

    val snoozeMinutes get() = values["snooze_minutes"]?.toIntOrNull()?.takeIf { it in 5..720 } ?: 60

    private fun minutes(key: String, fallback: Int): Int =
        values[key]?.toIntOrNull()?.takeIf { it in 0 until 24 * 60 } ?: fallback
}

/**
 * Active tasks as of [today]: daily tasks, one-time tasks that are open or were
 * finished today, and unfinished goals. Each kind is in display order.
 */
data class Snapshot(
    val today: LocalDate,
    val settings: Settings,
    val tasks: List<TaskItem>,
    /** Time of day when the snapshot was taken. */
    val nowMinutes: Int = 0,
) {
    fun of(kind: TaskKind) = tasks.filter { it.kind == kind }

    /** Daily tasks that count towards today, essential ones first. */
    val daily: List<TaskItem>
        get() = (of(TaskKind.ESSENTIAL) + of(TaskKind.FLEXIBLE))
            .filter { it.dueToday || it.doneToday }

    /** The start of the time window of unfinished daily tasks, as reminders of today. */
    val starts: List<Scheduling.Reminder>
        get() = daily.filter { it.dueToday && !it.doneToday && it.windowStart != null }.map {
            Scheduling.Reminder(it.id, today.toEpochDay(), 0, it.windowStart, it.updatedAt)
        }

    /** Times of day at which some daily task becomes or stops being available. */
    val windowBoundaries: Set<Int>
        get() = tasks.filter { it.kind.isDaily }
            .flatMap { listOfNotNull(it.windowStart, it.windowEnd) }.toSet()

    val reminders: List<Scheduling.Reminder>
        get() = tasks.mapNotNull {
            if (it.kind != TaskKind.ONE_TIME || it.doneToday ||
                it.dueDay == null || it.reminderDaysBefore == null
            ) {
                null
            } else {
                Scheduling.Reminder(
                    it.id, it.dueDay, it.reminderDaysBefore, it.reminderMinutes, it.updatedAt,
                )
            }
        }
}

/** Exactly what one completion changed, so that it can be reverted. */
data class CompletionResult(
    val taskId: Long,
    val kind: TaskKind,
    val day: Long,
    val completedAt: Long,
    val subtaskIds: List<Long>,
) {
    fun toJson(): JSONObject = JSONObject()
        .put("taskId", taskId)
        .put("kind", kind.dbName)
        .put("day", day)
        .put("completedAt", completedAt)
        .put("subtaskIds", JSONArray(subtaskIds))

    companion object {
        fun fromJson(json: JSONObject): CompletionResult {
            val ids = json.getJSONArray("subtaskIds")
            return CompletionResult(
                json.getLong("taskId"),
                TaskKind.of(json.getString("kind")),
                json.getLong("day"),
                json.getLong("completedAt"),
                List(ids.length()) { ids.getLong(it) },
            )
        }
    }
}

/** Direct access to the SQLite file owned by lib/data/app_database.dart. */
class AmdaitStore private constructor(private val db: SQLiteDatabase) {
    fun snapshot(today: LocalDate = LocalDate.now()): Snapshot {
        val day = today.toEpochDay()
        val settings = Settings(
            query("SELECT key, value FROM settings") { it.getString(0) to it.getString(1) }.toMap(),
        )
        val revisions = query(
            "SELECT task_id, effective_day, weekdays, end_day FROM schedule_revisions",
        ) { it.getLong(0) to ScheduleRevision(it.getLong(1), it.getInt(2), it.longOrNull(3)) }
            .groupBy({ it.first }, { it.second })
        val pauses = query("SELECT task_id, start_day, end_day FROM pauses") {
            it.getLong(0) to Pause(it.getLong(1), it.longOrNull(2))
        }.groupBy({ it.first }, { it.second })
        val logged = query("SELECT task_id FROM completions WHERE day = ?", day) { it.getLong(0) }
            .toSet()
        // Daily tasks keep subtask state per day, the other kinds in is_done.
        val subtasks = query(
            """
            SELECT s.task_id, COUNT(*), SUM(s.is_done), COUNT(c.day)
            FROM subtasks s
            LEFT JOIN subtask_completions c ON c.subtask_id = s.id AND c.day = ?
            WHERE s.deleted_at IS NULL
            GROUP BY s.task_id""",
            day,
        ) { it.getLong(0) to Triple(it.getInt(1), it.getInt(2), it.getInt(3)) }.toMap()

        // Until the app is opened after an update the columns do not exist yet.
        val windowColumns = if (db.version < 2) "NULL, NULL" else "window_start, window_end"
        val zone = ZoneId.systemDefault()
        val tasks = query(
            """
            SELECT id, kind, title, position, start_day, due_day, reminder_days_before,
                   reminder_minutes, updated_at, completed_at, icon, $windowColumns
            FROM tasks
            WHERE deleted_at IS NULL AND archived_at IS NULL
            ORDER BY position, id""",
        ) { row ->
            val id = row.getLong(0)
            val kind = TaskKind.of(row.getString(1))
            val startDay = row.longOrNull(4)
            val completedAt = row.longOrNull(9)
            val doneToday = if (kind == TaskKind.ONE_TIME) {
                completedAt != null &&
                    Instant.ofEpochMilli(completedAt).atZone(zone).toLocalDate() == today
            } else {
                id in logged
            }
            val hidden = !kind.isDaily && completedAt != null &&
                !(kind == TaskKind.ONE_TIME && doneToday)
            val (total, done, doneOnDay) = subtasks[id] ?: Triple(0, 0, 0)
            val dueToday = kind.isDaily && startDay != null &&
                Recurrence(startDay, revisions[id].orEmpty(), pauses[id].orEmpty()).isDueOn(day)
            if (hidden) {
                null
            } else {
                TaskItem(
                    id = id,
                    kind = kind,
                    title = row.getString(2),
                    position = row.getInt(3),
                    startDay = startDay,
                    dueDay = row.longOrNull(5),
                    reminderDaysBefore = row.longOrNull(6)?.toInt(),
                    reminderMinutes = row.longOrNull(7)?.toInt(),
                    updatedAt = row.getLong(8),
                    dueToday = dueToday,
                    doneToday = doneToday,
                    doneSubtasks = if (kind.isDaily) doneOnDay else done,
                    totalSubtasks = total,
                    icon = row.getString(10),
                    windowStart = row.longOrNull(11)?.toInt(),
                    windowEnd = row.longOrNull(12)?.toInt(),
                )
            }
        }.filterNotNull()

        // A stable sort keeps the manual order among equal due days.
        val ordered = if (settings.sortOneTimeByDue) {
            val (oneTime, others) = tasks.partition { it.kind == TaskKind.ONE_TIME }
            others + oneTime.sortedBy { it.dueDay ?: Long.MAX_VALUE }
        } else {
            tasks
        }
        val time = LocalTime.now()
        return Snapshot(today, settings, ordered, time.hour * 60 + time.minute)
    }

    /** Returns null when there was nothing to record, so repeating it is harmless. */
    fun complete(taskId: Long, today: LocalDate): CompletionResult? = transaction {
        val day = today.toEpochDay()
        val task = query(
            """
            SELECT kind, start_day, completed_at FROM tasks
            WHERE id = ? AND deleted_at IS NULL AND archived_at IS NULL""",
            taskId,
        ) { Triple(TaskKind.of(it.getString(0)), it.longOrNull(1), it.longOrNull(2)) }
            .firstOrNull() ?: return@transaction null
        val (kind, startDay, completedAt) = task
        if (!kind.isDaily && completedAt != null) return@transaction null
        if (kind.isDaily && (startDay == null || !recurrence(taskId, startDay).isDueOn(day))) {
            return@transaction null
        }

        val now = System.currentTimeMillis()
        if (kind == TaskKind.ONE_TIME) {
            update("UPDATE tasks SET completed_at = ? WHERE id = ?", now, taskId)
        } else {
            val inserted = db.insertWithOnConflict(
                "completions",
                null,
                ContentValues().apply {
                    put("task_id", taskId)
                    put("day", day)
                    put("completed_at", now)
                },
                SQLiteDatabase.CONFLICT_IGNORE,
            )
            if (inserted == -1L) return@transaction null
        }

        val newlyDone = when {
            kind.isDaily -> query(
                """
                SELECT id FROM subtasks WHERE task_id = ? AND deleted_at IS NULL
                AND id NOT IN (SELECT subtask_id FROM subtask_completions WHERE day = ?)""",
                taskId, day,
            ) { it.getLong(0) }.onEach {
                update("INSERT INTO subtask_completions (subtask_id, day) VALUES (?, ?)", it, day)
            }
            kind == TaskKind.ONE_TIME -> query(
                "SELECT id FROM subtasks WHERE task_id = ? AND deleted_at IS NULL AND is_done = 0",
                taskId,
            ) { it.getLong(0) }.onEach {
                update("UPDATE subtasks SET is_done = 1 WHERE id = ?", it)
            }
            // Practising a goal leaves its stages alone.
            else -> emptyList()
        }
        CompletionResult(taskId, kind, day, now, newlyDone)
    }

    /** Marks a task as not done on [today], as unticking it in the app does. */
    fun reopen(taskId: Long, today: LocalDate): Boolean = transaction {
        val day = today.toEpochDay()
        val kind = query("SELECT kind FROM tasks WHERE id = ? AND deleted_at IS NULL", taskId) {
            TaskKind.of(it.getString(0))
        }.firstOrNull() ?: return@transaction false
        val changed = if (kind == TaskKind.ONE_TIME) {
            update(
                "UPDATE tasks SET completed_at = NULL WHERE id = ? AND completed_at IS NOT NULL",
                taskId,
            )
        } else {
            update("DELETE FROM completions WHERE task_id = ? AND day = ?", taskId, day)
        }
        if (changed == 0) return@transaction false
        if (kind == TaskKind.ONE_TIME) {
            update("UPDATE subtasks SET is_done = 0 WHERE task_id = ? AND deleted_at IS NULL", taskId)
        } else if (kind.isDaily) {
            update(
                """
                DELETE FROM subtask_completions WHERE day = ? AND subtask_id IN
                (SELECT id FROM subtasks WHERE task_id = ? AND deleted_at IS NULL)""",
                day, taskId,
            )
        }
        true
    }

    /** Does nothing if the completion was since removed or replaced. */
    fun undo(result: CompletionResult): Boolean = transaction {
        val changed = if (result.kind == TaskKind.ONE_TIME) {
            update(
                "UPDATE tasks SET completed_at = NULL WHERE id = ? AND completed_at = ?",
                result.taskId, result.completedAt,
            )
        } else {
            update(
                "DELETE FROM completions WHERE task_id = ? AND day = ? AND completed_at = ?",
                result.taskId, result.day, result.completedAt,
            )
        }
        if (changed == 0) return@transaction false
        for (id in result.subtaskIds) {
            if (result.kind == TaskKind.ONE_TIME) {
                update("UPDATE subtasks SET is_done = 0 WHERE id = ?", id)
            } else {
                update(
                    "DELETE FROM subtask_completions WHERE subtask_id = ? AND day = ?",
                    id, result.day,
                )
            }
        }
        true
    }

    private fun recurrence(taskId: Long, startDay: Long) = Recurrence(
        startDay,
        query(
            "SELECT effective_day, weekdays, end_day FROM schedule_revisions WHERE task_id = ?",
            taskId,
        ) { ScheduleRevision(it.getLong(0), it.getInt(1), it.longOrNull(2)) },
        query("SELECT start_day, end_day FROM pauses WHERE task_id = ?", taskId) {
            Pause(it.getLong(0), it.longOrNull(1))
        },
    )

    private fun <T> query(sql: String, vararg args: Any, map: (Cursor) -> T): List<T> =
        db.rawQuery(sql, args.map { it.toString() }.toTypedArray()).use { cursor ->
            buildList { while (cursor.moveToNext()) add(map(cursor)) }
        }

    private fun update(sql: String, vararg args: Any): Int =
        db.compileStatement(sql).use { statement ->
            args.forEachIndexed { index, value ->
                statement.bindLong(index + 1, (value as Number).toLong())
            }
            statement.executeUpdateDelete()
        }

    private fun <T> transaction(block: () -> T): T {
        db.beginTransactionNonExclusive()
        try {
            val result = block()
            db.setTransactionSuccessful()
            return result
        } finally {
            db.endTransaction()
        }
    }

    private fun Cursor.longOrNull(column: Int): Long? =
        if (isNull(column)) null else getLong(column)

    companion object {
        private const val OLDEST_SCHEMA_VERSION = 1
        private const val SCHEMA_VERSION = 2
        private const val TAG = "AmdaitStore"

        /**
         * Opens the database for one unit of work. Returns null when the app has
         * not created it yet, its schema differs or it cannot be used.
         */
        fun <T> use(context: Context, block: (AmdaitStore) -> T): T? {
            val file = context.getDatabasePath("amdait.db")
            if (!file.exists()) return null
            return try {
                SQLiteDatabase.openDatabase(
                    file.path,
                    null,
                    SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.NO_LOCALIZED_COLLATORS,
                    // The default handler deletes a corrupt file, which would destroy user data.
                    { Log.e(TAG, "Database reported as corrupt") },
                ).use { db ->
                    if (db.version !in OLDEST_SCHEMA_VERSION..SCHEMA_VERSION) return null
                    db.setForeignKeyConstraintsEnabled(true)
                    block(AmdaitStore(db))
                }
            } catch (error: Exception) {
                Log.e(TAG, "Database access failed", error)
                null
            }
        }
    }
}
