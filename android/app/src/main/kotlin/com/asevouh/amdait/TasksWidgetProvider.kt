package com.asevouh.amdait

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews

/**
 * The large widget, and the base of the other picker entries. They differ only
 * in their initial size; the content follows the actual size.
 */
open class TasksWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        SyncCoordinator.requestFrom(this, context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
        options: Bundle,
    ) {
        // From API 31 the launcher picks among the layouts by itself.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            SyncCoordinator.requestFrom(this, context)
        }
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        val state = NativeState(context)
        ids.forEach(state::removeWidget)
    }

    companion object {
        private const val MAX_ROWS = 30
        private const val UNDO_MILLIS = 10 * 60 * 1000L

        private val providers = listOf(
            TasksWidgetProvider::class.java,
            SmallTasksWidgetProvider::class.java,
            MediumTasksWidgetProvider::class.java,
        )

        fun isPlaced(context: Context): Boolean {
            val manager = AppWidgetManager.getInstance(context) ?: return false
            return providers.any {
                manager.getAppWidgetIds(ComponentName(context, it)).isNotEmpty()
            }
        }

        /** A null snapshot means that the database is not available. */
        fun updateAll(context: Context, snapshot: Snapshot?) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = providers.flatMap {
                manager.getAppWidgetIds(ComponentName(context, it)).asList()
            }.toIntArray()
            val icons = TaskIcons(context)
            for (id in ids) {
                manager.updateAppWidget(id, Widget(context, id, snapshot, icons).views(manager))
            }
            // Only the service based list has to be told to reload.
            if (ids.isNotEmpty() && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                manager.notifyAppWidgetViewDataChanged(ids, R.id.widget_list)
            }
        }

        /** The current size of a widget below API 31, where there is one layout at a time. */
        fun specOf(context: Context, manager: AppWidgetManager, widgetId: Int): WidgetSpec {
            val options = manager.getAppWidgetOptions(widgetId)
            val portrait = context.resources.configuration.orientation ==
                Configuration.ORIENTATION_PORTRAIT
            val width = options.getInt(
                if (portrait) {
                    AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
                } else {
                    AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
                },
            )
            val height = options.getInt(
                if (portrait) {
                    AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
                } else {
                    AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
                },
            )
            // Some launchers report nothing; assume the large widget then.
            return WidgetSpec.of(
                width.takeIf { it > 0 } ?: 250,
                height.takeIf { it > 0 } ?: WidgetSpec.LIST_HEIGHT,
            )
        }

        fun checkIcon(kind: TaskKind) = when (kind) {
            TaskKind.ESSENTIAL -> R.drawable.ic_check_essential
            TaskKind.FLEXIBLE -> R.drawable.ic_check_flexible
            TaskKind.ONE_TIME -> R.drawable.ic_check_one_time
            TaskKind.GOAL -> R.drawable.ic_check_goal
        }

        fun doneIcon(kind: TaskKind) = when (kind) {
            TaskKind.ESSENTIAL -> R.drawable.ic_done_essential
            TaskKind.FLEXIBLE -> R.drawable.ic_done_flexible
            TaskKind.ONE_TIME -> R.drawable.ic_done_one_time
            TaskKind.GOAL -> R.drawable.ic_done_goal
        }

        /** Row icons stay small: all rows share the 1 MB limit of a binder transaction. */
        fun rowIconPx(context: Context) =
            (24 * context.resources.displayMetrics.density).toInt().coerceAtMost(48)
    }

    /** Builds the views of one widget. */
    private class Widget(
        private val context: Context,
        private val widgetId: Int,
        private val snapshot: Snapshot?,
        private val icons: TaskIcons,
    ) {
        private val content = snapshot?.let {
            WidgetContent.of(it, NativeState(context).widgetGroups(widgetId))
        }

        fun views(manager: AppWidgetManager): RemoteViews {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                return views(specOf(context, manager, widgetId))
            }
            // The launcher picks the closest size that fits, so every width needs every
            // height. The narrow key is below two cells to still match tight launchers.
            val sizes = listOf(100, WidgetSpec.WIDE_WIDTH).flatMap { width ->
                listOf(40, WidgetSpec.TALL_HEIGHT, WidgetSpec.LIST_HEIGHT).map { width to it }
            }
            return RemoteViews(
                sizes.associate { (width, height) ->
                    SizeF(width.toFloat(), height.toFloat()) to views(WidgetSpec.of(width, height))
                },
            )
        }

        private fun views(spec: WidgetSpec) = if (spec.list) list(spec) else compact(spec)

        private fun list(spec: WidgetSpec): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_list)
            views.setOnClickPendingIntent(R.id.widget_header, openApp())
            views.setOnClickPendingIntent(R.id.widget_empty, openApp())
            bindUndo(views, visible = undoAvailable())

            bindRows(views, spec)
            views.setPendingIntentTemplate(
                R.id.widget_list, ActionReceiver.completeTemplate(context, widgetId),
            )

            val total = content?.total ?: 0
            views.setTextViewText(R.id.widget_count, count().orEmpty())
            views.setViewVisibility(
                R.id.widget_progress, if (total > 0) View.VISIBLE else View.GONE,
            )
            views.setProgressBar(R.id.widget_progress, maxOf(total, 1), content?.done ?: 0, false)

            // With every task done the list still shows them, so the title says it.
            val empty = emptyText().takeIf { content?.rows.isNullOrEmpty() }
            val allDone = content?.allDone == true && empty == null && !spec.narrow
            views.setTextViewText(
                R.id.widget_heading,
                context.arabic().getString(
                    if (allDone) R.string.widget_all_done else R.string.widget_label,
                ),
            )
            views.setViewVisibility(R.id.widget_list, if (empty == null) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_empty, if (empty == null) View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.widget_empty, empty.orEmpty())
            return views
        }

        private fun bindRows(views: RemoteViews, spec: WidgetSpec) {
            // The service based adapter is unreliable for updates on recent versions.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val items = RemoteViews.RemoteCollectionItems.Builder()
                    .setHasStableIds(true)
                    .setViewTypeCount(1)
                if (snapshot != null) {
                    val today = snapshot.today.toEpochDay()
                    // The rows travel in one binder transaction, so their number is bounded.
                    content?.rows.orEmpty().take(MAX_ROWS).forEach {
                        items.addItem(it.id, taskRow(context, it, today, snapshot.nowMinutes, spec.narrow, icons))
                    }
                }
                views.setRemoteAdapter(R.id.widget_list, items.build())
            } else {
                val adapter = Intent(context, TasksWidgetService::class.java)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
                    .setData(Uri.parse("amdait://widget/$widgetId"))
                @Suppress("DEPRECATION")
                views.setRemoteAdapter(R.id.widget_list, adapter)
            }
        }

        private fun compact(spec: WidgetSpec): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_compact)
            views.setOnClickPendingIntent(R.id.widget_texts, openApp())
            val vertical = if (spec.tall) dp(6) else 0
            val horizontal = dp(if (spec.tall) 6 else 2)
            views.setViewPadding(
                android.R.id.background, horizontal, vertical, horizontal, vertical,
            )
            // A narrow widget keeps only what is needed to read and complete the task.
            val undo = !spec.narrow && undoAvailable()
            bindUndo(views, visible = undo)

            val remaining = content?.remaining.orEmpty()
            val index = if (remaining.isEmpty()) {
                0
            } else {
                Math.floorMod(NativeState(context).widgetIndex(widgetId), remaining.size)
            }
            val task = remaining.getOrNull(index)
            views.setTextViewText(R.id.widget_title, task?.title ?: emptyText().orEmpty())
            views.setInt(R.id.widget_title, "setMaxLines", if (spec.tall) 2 else 1)
            val count = count()
            views.setTextViewText(R.id.widget_count, count.orEmpty())
            views.setViewVisibility(
                R.id.widget_count, if (count == null) View.GONE else View.VISIBLE,
            )
            views.setViewVisibility(
                R.id.widget_next,
                if (!spec.narrow && remaining.size > 1) View.VISIBLE else View.GONE,
            )
            views.setViewVisibility(
                R.id.widget_check, if (task == null) View.GONE else View.VISIBLE,
            )
            if (task != null && snapshot != null) {
                views.setImageViewResource(R.id.widget_check, checkIcon(task.kind))
                views.setContentDescription(
                    R.id.widget_check,
                    context.arabic().getString(R.string.widget_complete, task.title),
                )
                views.setOnClickPendingIntent(
                    R.id.widget_check,
                    ActionReceiver.complete(
                        context, task.id, snapshot.today.toEpochDay(), widgetId,
                    ),
                )
            }
            views.setOnClickPendingIntent(
                R.id.widget_next,
                ActionReceiver.widgetButton(context, ActionReceiver.ACTION_NEXT, widgetId),
            )
            return views
        }

        private fun undoAvailable(): Boolean {
            val undo = NativeState(context).undo
            return snapshot != null && undo != null && undo.widgetId == widgetId &&
                undo.result.day == snapshot.today.toEpochDay() &&
                System.currentTimeMillis() - undo.at < UNDO_MILLIS
        }

        private fun bindUndo(views: RemoteViews, visible: Boolean) {
            views.setViewVisibility(R.id.widget_undo, if (visible) View.VISIBLE else View.GONE)
            views.setOnClickPendingIntent(
                R.id.widget_undo,
                ActionReceiver.widgetButton(context, ActionReceiver.ACTION_UNDO, widgetId),
            )
        }

        private fun count() = content?.takeIf { it.total > 0 }?.let { "${it.done}/${it.total}" }

        private fun emptyText(): String? {
            val id = when {
                content == null -> R.string.widget_open_app
                content.remaining.isNotEmpty() -> return null
                content.allDone -> R.string.widget_all_done
                content.rows.any { !it.doneToday } -> R.string.widget_nothing_now
                else -> R.string.widget_nothing_today
            }
            return context.arabic().getString(id)
        }

        private fun dp(value: Int) = TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP, value.toFloat(), context.resources.displayMetrics,
        ).toInt()

        private fun openApp(): PendingIntent = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

class SmallTasksWidgetProvider : TasksWidgetProvider()

class MediumTasksWidgetProvider : TasksWidgetProvider()
