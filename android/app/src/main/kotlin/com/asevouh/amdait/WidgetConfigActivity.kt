package com.asevouh.amdait

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.WindowInsets
import android.widget.Button
import android.widget.CheckBox

/** Chooses the task groups of one widget. */
class WidgetConfigActivity : Activity() {
    private val boxes by lazy {
        mapOf(
            TaskKind.ESSENTIAL to findViewById<CheckBox>(R.id.group_essential),
            TaskKind.FLEXIBLE to findViewById(R.id.group_flexible),
            TaskKind.ONE_TIME to findViewById(R.id.group_one_time),
            TaskKind.GOAL to findViewById(R.id.group_goal),
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Leaving without saving must not add or change the widget.
        setResult(RESULT_CANCELED)
        val widgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }
        setContentView(R.layout.widget_config)
        keepClearOfSystemBars(findViewById(R.id.config_root))

        val state = NativeState(this)
        val save = findViewById<Button>(R.id.config_save)
        if (savedInstanceState == null) {
            val selected = state.widgetGroups(widgetId)
            boxes.forEach { (kind, box) -> box.isChecked = kind in selected }
        }
        boxes.values.forEach { box ->
            box.setOnCheckedChangeListener { _, _ -> save.isEnabled = anyChecked() }
        }
        save.setOnClickListener {
            state.setWidgetGroups(widgetId, boxes.filterValues { it.isChecked }.keys)
            state.setWidgetIndex(widgetId, 0)
            SyncCoordinator.request(this)
            setResult(
                RESULT_OK,
                Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId),
            )
            finish()
        }
    }

    override fun onRestoreInstanceState(savedInstanceState: Bundle) {
        super.onRestoreInstanceState(savedInstanceState)
        findViewById<Button>(R.id.config_save).isEnabled = anyChecked()
    }

    private fun anyChecked() = boxes.values.any { it.isChecked }

    /** Edge-to-edge is enforced from API 35, so the system bars are padded away. */
    private fun keepClearOfSystemBars(root: View) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        root.setOnApplyWindowInsetsListener { view, insets ->
            val bars = insets.getInsets(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
            )
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            WindowInsets.CONSUMED
        }
    }
}
