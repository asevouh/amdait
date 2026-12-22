package com.asevouh.amdait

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

    var dueCheckedUntil: Long?
        get() = long("due_checked_until")
        set(value) = edit { putLongOrRemove("due_checked_until", value) }

    /** Task notifications posted and not yet cancelled, by task id. */
    var children: Map<Long, ChildRecord>
        get() = map("children") {
            ChildRecord(it.getLong("day"), it.getLong("postedAt"), it.getString("signature"))
        }
        set(value) = putMap("children", value) {
            JSONObject()
                .put("day", it.day)
                .put("postedAt", it.postedAt)
                .put("signature", it.signature)
        }

    var snoozes: Map<Long, Snooze>
        get() = map("snoozes") { Snooze(it.getLong("day"), it.getLong("until")) }
        set(value) = putMap("snoozes", value) {
            JSONObject().put("day", it.day).put("until", it.until)
        }

    /** Completions made from notifications, by task id. */
    var undos: Map<Long, NotificationUndo>
        get() = map("notification_undos") {
            NotificationUndo(
                CompletionResult.fromJson(it.getJSONObject("result")), it.getLong("until"),
            )
        }
        set(value) = putMap("notification_undos", value) {
            JSONObject().put("result", it.result.toJson()).put("until", it.until)
        }

    /** Tasks whose notification the next sync has to bring back after an undo. */
    var restored: Set<Long>
        get() = prefs.getString("restored", "")!!.split(',').mapNotNull { it.toLongOrNull() }
            .toSet()
        set(value) = edit { putString("restored", value.joinToString(",")) }

    var summarySignature: String?
        get() = prefs.getString("summary_signature", null)
        set(value) = edit { putString("summary_signature", value) }

    fun clearNotifications() = edit {
        remove("children")
        remove("snoozes")
        remove("notification_undos")
        remove("restored")
        remove("summary_signature")
    }

    /** Code points of the icon font by catalog key, as sent by the app. */
    val icons: Map<String, Int>
        get() = prefs.getString("icons", null)?.let {
            val json = JSONObject(it)
            json.keys().asSequence().associateWith(json::getInt)
        }.orEmpty()

    /** Returns whether anything changed. */
    fun setIcons(value: Map<String, Int>): Boolean {
        if (value == icons) return false
        edit { putString("icons", JSONObject(value).toString()) }
        return true
    }

    /** Remembers the task outside its time window whose row was tapped once. */
    fun askToConfirm(taskId: Long) = edit {
        putLong("confirm_task", taskId)
        putLong("confirm_at", System.currentTimeMillis())
    }

    fun isConfirming(taskId: Long) = prefs.getLong("confirm_task", -1) == taskId &&
        System.currentTimeMillis() - prefs.getLong("confirm_at", 0) in 0 until 60_000L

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

    private fun <T> map(key: String, decode: (JSONObject) -> T): Map<Long, T> {
        val json = JSONObject(prefs.getString(key, null) ?: return emptyMap())
        return json.keys().asSequence().associate { it.toLong() to decode(json.getJSONObject(it)) }
    }

    private fun <T> putMap(key: String, value: Map<Long, T>, encode: (T) -> JSONObject) = edit {
        val json = JSONObject()
        value.forEach { (id, item) -> json.put(id.toString(), encode(item)) }
        putString(key, json.toString())
    }

    private fun long(key: String): Long? =
        if (prefs.contains(key)) prefs.getLong(key, 0) else null

    private fun SharedPreferences.Editor.putLongOrRemove(key: String, value: Long?) {
        if (value == null) remove(key) else putLong(key, value)
    }

    private inline fun edit(block: SharedPreferences.Editor.() -> Unit) =
        prefs.edit().apply(block).apply()
}
