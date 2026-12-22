package com.asevouh.amdait

import android.content.Context
import android.content.res.Configuration
import java.util.Locale

/**
 * The text is Arabic whatever the device language is. Plural rules follow the
 * locale of the configuration, so resources must be read through this context.
 */
fun Context.arabic(): Context = createConfigurationContext(
    Configuration(resources.configuration).apply { setLocale(Locale.forLanguageTag("ar")) },
)

/** Calm due text relative to [today]. Call on an [arabic] context. */
fun Context.dueLabel(dueDay: Long, today: Long): String {
    val days = (dueDay - today).toInt()
    return when {
        days < 0 -> getString(R.string.due_overdue)
        days == 0 -> getString(R.string.due_today)
        days == 1 -> getString(R.string.due_tomorrow)
        // Digits are passed as text so that they stay the same as in the app.
        else -> resources.getQuantityString(R.plurals.due_in_days, days, days.toString())
    }
}

/** A time of day as the app writes it, for example 4:00 PM in Arabic. */
fun Context.timeLabel(minutes: Int): String {
    val hour = minutes / 60
    val clock = "%d:%02d".format(Locale.ROOT, (hour + 11) % 12 + 1, minutes % 60)
    return getString(if (hour < 12) R.string.time_am else R.string.time_pm, clock)
}

/** What to know about the time of day of an unfinished daily task, if anything. */
fun Context.windowLabel(task: TaskItem, nowMinutes: Int): String? =
    when (task.windowAt(nowMinutes)) {
        WindowState.BEFORE -> getString(R.string.window_starts, timeLabel(task.windowStart!!))
        WindowState.AFTER -> getString(R.string.window_ended)
        WindowState.OPEN -> task.windowEnd?.let { getString(R.string.window_until, timeLabel(it)) }
    }
