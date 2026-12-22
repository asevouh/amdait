package com.example.amdait

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONObject

/** Small state of the native side that does not belong in the database. */
class NativeState(context: Context) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences("amdait_native", Context.MODE_PRIVATE)

    var morning: Scheduling.MorningState
        get() = Scheduling.MorningState(
            postedDay = long("morning_posted_day"),
            lastMinutes = long("morning_last_minutes")?.toInt(),
            lastEnabled = prefs.getBoolean("morning_last_enabled", false),
        )
        set(value) = edit {
            putLongOrRemove("morning_posted_day", value.postedDay)
            putLongOrRemove("morning_last_minutes", value.lastMinutes?.toLong())
            putBoolean("morning_last_enabled", value.lastEnabled)
        }

    /** Day the morning notification on screen was last built for. */
    var morningShownDay: Long?
        get() = long("morning_shown_day")
        set(value) = edit { putLongOrRemove("morning_shown_day", value) }

    var morningDoneShown: Boolean
        get() = prefs.getBoolean("morning_done_shown", false)
        set(value) = edit { putBoolean("morning_done_shown", value) }

    var dueCheckedUntil: Long?
        get() = long("due_checked_until")
        set(value) = edit { putLongOrRemove("due_checked_until", value) }

    /** Tasks listed in the due reminder notification. */
    var dueIds: List<Long>
        get() = prefs.getString("due_ids", "")!!.split(',').mapNotNull { it.toLongOrNull() }
        set(value) = edit { putString("due_ids", value.joinToString(",")) }

    data class Undo(val result: CompletionResult, val widgetId: Int, val at: Long)

    var undo: Undo?
        get() = prefs.getString("undo", null)?.let {
            val json = JSONObject(it)
            Undo(
                CompletionResult.fromJson(json.getJSONObject("result")),
                json.getInt("widgetId"),
                json.getLong("at"),
            )
        }
        set(value) = edit {
            if (value == null) {
                remove("undo")
            } else {
                val json = JSONObject()
                    .put("result", value.result.toJson())
                    .put("widgetId", value.widgetId)
                    .put("at", value.at)
                putString("undo", json.toString())
            }
        }

    fun widgetGroups(widgetId: Int): Set<TaskKind> =
        prefs.getString("widget_groups_$widgetId", null)
            ?.split(',')
            ?.mapNotNull { name -> TaskKind.entries.firstOrNull { it.dbName == name } }
            ?.toSet()
            ?: setOf(TaskKind.ESSENTIAL, TaskKind.FLEXIBLE)

    fun setWidgetGroups(widgetId: Int, groups: Set<TaskKind>) = edit {
        putString("widget_groups_$widgetId", groups.joinToString(",") { it.dbName })
    }

    /** Position of the task shown by a compact widget. */
    fun widgetIndex(widgetId: Int): Int = prefs.getInt("widget_index_$widgetId", 0)

    fun setWidgetIndex(widgetId: Int, index: Int) = edit { putInt("widget_index_$widgetId", index) }

    fun removeWidget(widgetId: Int) = edit {
        remove("widget_groups_$widgetId")
        remove("widget_index_$widgetId")
    }

    private fun long(key: String): Long? =
        if (prefs.contains(key)) prefs.getLong(key, 0) else null

    private fun SharedPreferences.Editor.putLongOrRemove(key: String, value: Long?) {
        if (value == null) remove(key) else putLong(key, value)
    }

    private inline fun edit(block: SharedPreferences.Editor.() -> Unit) =
        prefs.edit().apply(block).apply()
}
