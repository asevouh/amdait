package com.example.amdait

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService

/** One row of the task list; its check button completes the task. */
fun taskRow(context: Context, task: TaskItem, today: Long): RemoteViews {
    val row = RemoteViews(context.packageName, R.layout.widget_row)
    val texts = context.arabic()

    row.setImageViewResource(R.id.row_check, TasksWidgetProvider.checkIcon(task.kind))
    row.setContentDescription(
        R.id.row_check, texts.getString(R.string.widget_complete, task.title),
    )
    row.setTextViewText(R.id.row_title, task.title)

    val subtasks = "${task.doneSubtasks}/${task.totalSubtasks}"
    row.setTextViewText(R.id.row_subtasks, subtasks)
    row.setViewVisibility(
        R.id.row_subtasks, if (task.totalSubtasks > 0) View.VISIBLE else View.GONE,
    )

    val due = task.dueDay.takeIf { task.kind == TaskKind.ONE_TIME }
    row.setViewVisibility(R.id.row_due, if (due == null) View.GONE else View.VISIBLE)
    if (due != null) {
        row.setTextViewText(R.id.row_due, texts.dueLabel(due, today))
        val color = when {
            due < today -> R.color.overdue
            due == today -> R.color.due
            else -> R.color.text_secondary
        }
        row.setTextColor(R.id.row_due, context.getColor(color))
    }

    row.setOnClickFillInIntent(
        R.id.row_check,
        Intent()
            .putExtra(ActionReceiver.EXTRA_TASK_ID, task.id)
            .putExtra(ActionReceiver.EXTRA_DAY, today),
    )
    return row
}

/** Feeds the list below API 31; later versions receive the rows with the widget. */
class TasksWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = TaskRows(
        applicationContext,
        intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID,
        ),
    )
}

private class TaskRows(private val context: Context, private val widgetId: Int) :
    RemoteViewsService.RemoteViewsFactory {

    private var tasks = emptyList<TaskItem>()
    private var today = 0L

    override fun onCreate() = Unit

    override fun onDataSetChanged() {
        val snapshot = AmdaitStore.use(context) { it.snapshot() }
        tasks = snapshot?.let {
            WidgetContent.of(it, NativeState(context).widgetGroups(widgetId)).remaining
        }.orEmpty()
        today = snapshot?.today?.toEpochDay() ?: 0L
    }

    override fun onDestroy() = Unit

    override fun getCount() = tasks.size

    override fun getViewAt(position: Int): RemoteViews =
        tasks.getOrNull(position)?.let { taskRow(context, it, today) }
            ?: RemoteViews(context.packageName, R.layout.widget_row)

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount() = 1

    override fun getItemId(position: Int) = tasks.getOrNull(position)?.id ?: position.toLong()

    override fun hasStableIds() = true
}
