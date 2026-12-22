package com.example.amdait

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
import android.view.View
import android.widget.RemoteViews

class TasksWidgetProvider : AppWidgetProvider() {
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
        /** Lowest height that fits the header and a row of the list. */
        private const val LIST_MIN_HEIGHT_DP = 130
        private const val MAX_ROWS = 40
        private const val UNDO_MILLIS = 10 * 60 * 1000L

        /** A null snapshot means that the database is not available. */
        fun updateAll(context: Context, snapshot: Snapshot?) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = manager.getAppWidgetIds(
                ComponentName(context, TasksWidgetProvider::class.java),
            )
            for (id in ids) {
                manager.updateAppWidget(id, views(context, manager, id, snapshot))
            }
            // Only the service based list has to be told to reload.
            if (ids.isNotEmpty() && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                manager.notifyAppWidgetViewDataChanged(ids, R.id.widget_list)
            }
        }

        private fun views(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
            snapshot: Snapshot?,
        ): RemoteViews {
            val content = snapshot?.let {
                WidgetContent.of(it, NativeState(context).widgetGroups(widgetId))
            }
            fun compact() = compactViews(context, widgetId, snapshot, content)
            fun list() = listViews(context, widgetId, snapshot, content)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                return RemoteViews(
                    mapOf(
                        SizeF(100f, 40f) to compact(),
                        SizeF(100f, LIST_MIN_HEIGHT_DP.toFloat()) to list(),
                    ),
                )
            }
            val portrait = context.resources.configuration.orientation ==
                Configuration.ORIENTATION_PORTRAIT
            val height = manager.getAppWidgetOptions(widgetId).getInt(
                if (portrait) {
                    AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
                } else {
                    AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
                },
            )
            return if (height in 1 until LIST_MIN_HEIGHT_DP) compact() else list()
        }

        private fun listViews(
            context: Context,
            widgetId: Int,
            snapshot: Snapshot?,
            content: WidgetContent?,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_list)
            views.setOnClickPendingIntent(R.id.widget_header, openApp(context))
            views.setOnClickPendingIntent(R.id.widget_empty, openApp(context))
            bindUndo(context, views, widgetId, snapshot)

            bindRows(context, views, widgetId, snapshot, content)
            views.setPendingIntentTemplate(
                R.id.widget_list, ActionReceiver.completeTemplate(context, widgetId),
            )

            val total = content?.total ?: 0
            views.setTextViewText(R.id.widget_count, content?.let { count(it) } ?: "")
            views.setViewVisibility(
                R.id.widget_progress, if (total > 0) View.VISIBLE else View.INVISIBLE,
            )
            views.setProgressBar(R.id.widget_progress, maxOf(total, 1), content?.done ?: 0, false)

            val empty = emptyText(context, content)
            views.setViewVisibility(R.id.widget_list, if (empty == null) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_empty, if (empty == null) View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.widget_empty, empty ?: "")
            return views
        }

        private fun bindRows(
            context: Context,
            views: RemoteViews,
            widgetId: Int,
            snapshot: Snapshot?,
            content: WidgetContent?,
        ) {
            // The service based adapter is unreliable for updates on recent versions.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val items = RemoteViews.RemoteCollectionItems.Builder()
                    .setHasStableIds(true)
                    .setViewTypeCount(1)
                if (snapshot != null) {
                    val today = snapshot.today.toEpochDay()
                    // The rows travel in one binder transaction, so their number is bounded.
                    content?.remaining.orEmpty().take(MAX_ROWS).forEach {
                        items.addItem(it.id, taskRow(context, it, today))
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

        private fun compactViews(
            context: Context,
            widgetId: Int,
            snapshot: Snapshot?,
            content: WidgetContent?,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_compact)
            views.setOnClickPendingIntent(R.id.widget_texts, openApp(context))
            bindUndo(context, views, widgetId, snapshot)

            val remaining = content?.remaining.orEmpty()
            val index = if (remaining.isEmpty()) {
                0
            } else {
                Math.floorMod(NativeState(context).widgetIndex(widgetId), remaining.size)
            }
            val task = remaining.getOrNull(index)
            views.setTextViewText(
                R.id.widget_title, task?.title ?: emptyText(context, content).orEmpty(),
            )
            val count = content?.takeIf { it.total > 0 }?.let { count(it) }
            views.setTextViewText(R.id.widget_count, count ?: "")
            views.setViewVisibility(
                R.id.widget_count, if (count == null) View.GONE else View.VISIBLE,
            )
            views.setViewVisibility(
                R.id.widget_next, if (remaining.size > 1) View.VISIBLE else View.GONE,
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

        private fun bindUndo(
            context: Context,
            views: RemoteViews,
            widgetId: Int,
            snapshot: Snapshot?,
        ) {
            val undo = NativeState(context).undo
            val available = snapshot != null && undo != null && undo.widgetId == widgetId &&
                undo.result.day == snapshot.today.toEpochDay() &&
                System.currentTimeMillis() - undo.at < UNDO_MILLIS
            views.setViewVisibility(R.id.widget_undo, if (available) View.VISIBLE else View.GONE)
            views.setOnClickPendingIntent(
                R.id.widget_undo,
                ActionReceiver.widgetButton(context, ActionReceiver.ACTION_UNDO, widgetId),
            )
        }

        private fun count(content: WidgetContent) =
            if (content.total > 0) "${content.done}/${content.total}" else ""

        private fun emptyText(context: Context, content: WidgetContent?): String? {
            val id = when {
                content == null -> R.string.widget_open_app
                content.remaining.isNotEmpty() -> return null
                content.allDone -> R.string.widget_all_done
                else -> R.string.widget_nothing_today
            }
            return context.arabic().getString(id)
        }

        fun checkIcon(kind: TaskKind) = when (kind) {
            TaskKind.ESSENTIAL -> R.drawable.ic_check_essential
            TaskKind.FLEXIBLE -> R.drawable.ic_check_flexible
            TaskKind.ONE_TIME -> R.drawable.ic_check_one_time
            TaskKind.GOAL -> R.drawable.ic_check_goal
        }

        private fun openApp(context: Context): PendingIntent = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
