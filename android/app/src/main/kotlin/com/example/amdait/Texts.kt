package com.example.amdait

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
