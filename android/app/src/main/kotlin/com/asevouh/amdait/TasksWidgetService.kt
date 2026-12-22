package com.asevouh.amdait

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService

/** One row of the task list; its check button completes or reopens the task. */
fun taskRow(
    context: Context,
    task: TaskItem,
    today: Long,
    nowMinutes: Int,
    narrow: Boolean,
    icons: TaskIcons,
): RemoteViews {
    val row = RemoteViews(context.packageName, R.layout.widget_row)
    val texts = context.arabic()

    // Rows are recycled, so every property is set for both states.
    val done = task.doneToday
    val closed = !done && task.windowAt(nowMinutes) != WindowState.OPEN
    val confirming = closed && NativeState(context).isConfirming(task.id)
    row.setInt(
        R.id.row,
        "setBackgroundResource",
        if (done) R.drawable.widget_row_done_background else R.drawable.widget_row_background,
    )
    row.setImageViewResource(
        R.id.row_check,
        if (done) TasksWidgetProvider.doneIcon(task.kind) else TasksWidgetProvider.checkIcon(task.kind),
    )
    row.setContentDescription(
        R.id.row_check,
        texts.getString(if (done) R.string.widget_reopen else R.string.widget_complete, task.title),
    )
    row.setTextViewText(R.id.row_title, task.title)
    row.setTextColor(
        R.id.row_title,
        context.getColor(if (done || closed) R.color.text_secondary else R.color.text_primary),
    )
    row.setInt(R.id.row_icon, "setImageAlpha", if (done) 128 else 255)
    row.setInt(R.id.row_check, "setImageAlpha", if (closed) 110 else 255)

    val icon = if (narrow) {
        null
    } else {
        icons.bitmap(task, TasksWidgetProvider.rowIconPx(context))
    }
    row.setViewVisibility(R.id.row_icon, if (icon == null) View.GONE else View.VISIBLE)
    icon?.let { row.setImageViewBitmap(R.id.row_icon, it) }

    val subtasks = "${task.doneSubtasks}/${task.totalSubtasks}"
    row.setTextViewText(R.id.row_subtasks, subtasks)
    row.setViewVisibility(
        R.id.row_subtasks, if (!narrow && task.totalSubtasks > 0) View.VISIBLE else View.GONE,
    )

    val due = task.dueDay.takeIf { !narrow && !done && task.kind == TaskKind.ONE_TIME }
    val note = when {
        confirming -> texts.getString(R.string.window_confirm)
        due != null -> texts.dueLabel(due, today)
        // A narrow row only has room for why the task cannot be done now.
        task.kind.isDaily && !done && (closed || !narrow) -> texts.windowLabel(task, nowMinutes)
        else -> null
    }
    row.setViewVisibility(R.id.row_due, if (note == null) View.GONE else View.VISIBLE)
    if (note != null) {
        row.setTextViewText(R.id.row_due, note)
        val color = when {
            confirming -> R.color.due
            due == null -> R.color.text_secondary
            due < today -> R.color.overdue
            due == today -> R.color.due
            else -> R.color.text_secondary
        }
        row.setTextColor(R.id.row_due, context.getColor(color))
    }
    // The question replaces the title, which leaves it enough room in any width.
    row.setViewVisibility(R.id.row_title, if (confirming) View.GONE else View.VISIBLE)

    row.setOnClickFillInIntent(
        R.id.row_check,
        Intent()
            .putExtra(ActionReceiver.EXTRA_TASK_ID, task.id)
            .putExtra(ActionReceiver.EXTRA_DAY, today)
            .putExtra(ActionReceiver.EXTRA_REOPEN, done)
            .putExtra(ActionReceiver.EXTRA_CONFIRM, closed && !confirming),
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
    private var nowMinutes = 0
    private var narrow = false
    private var icons = TaskIcons(context)

    override fun onCreate() = Unit

    override fun onDataSetChanged() {
        val snapshot = AmdaitStore.use(context) { it.snapshot() }
        tasks = snapshot?.let {
            WidgetContent.of(it, NativeState(context).widgetGroups(widgetId)).rows
        }.orEmpty()
        today = snapshot?.today?.toEpochDay() ?: 0L
        nowMinutes = snapshot?.nowMinutes ?: 0
        narrow = TasksWidgetProvider
            .specOf(context, AppWidgetManager.getInstance(context), widgetId).narrow
        icons = TaskIcons(context)
    }

    override fun onDestroy() = Unit

    override fun getCount() = tasks.size

    override fun getViewAt(position: Int): RemoteViews =
        tasks.getOrNull(position)?.let { taskRow(context, it, today, nowMinutes, narrow, icons) }
            ?: RemoteViews(context.packageName, R.layout.widget_row)

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount() = 1

    override fun getItemId(position: Int) = tasks.getOrNull(position)?.id ?: position.toLong()

    override fun hasStableIds() = true
}
