package com.asevouh.amdait

/** What one widget shows for its selected groups. */
data class WidgetContent(
    /** Open tasks that can be done now. */
    val remaining: List<TaskItem>,
    /** Rows of the list: open tasks and, unless the app hides them, finished ones. */
    val rows: List<TaskItem>,
    val done: Int,
    val total: Int,
    /** Everything was done, as opposed to nothing being scheduled. */
    val allDone: Boolean,
) {

    companion object {
        fun of(snapshot: Snapshot, groups: Set<TaskKind>): WidgetContent {
            val today = snapshot.today.toEpochDay()
            val included = mutableListOf<TaskItem>()
            var done = 0
            var total = 0
            var practiced = 0
            for (kind in TaskKind.entries) {
                if (kind !in groups) continue
                for (task in snapshot.of(kind)) {
                    val shown = when {
                        kind.isDaily -> task.dueToday || task.doneToday
                        kind == TaskKind.ONE_TIME ->
                            task.doneToday || task.startDay == null || task.startDay <= today
                        else -> true
                    }
                    if (!shown) continue
                    // Goals are open-ended, so they are not part of the progress.
                    if (kind != TaskKind.GOAL) {
                        total++
                        if (task.doneToday) done++
                    } else if (task.doneToday) {
                        practiced++
                    }
                    included += task
                }
            }
            val (completed, open) = included.partition { it.doneToday }
            val byWindow = open.groupBy { it.windowAt(snapshot.nowMinutes) }
            val remaining = byWindow[WindowState.OPEN].orEmpty()
            val ordered = remaining + byWindow[WindowState.BEFORE].orEmpty() +
                byWindow[WindowState.AFTER].orEmpty()
            val rows = when (snapshot.settings.completedDisplay) {
                "hidden" -> ordered
                "inPlace" -> included
                else -> ordered + completed
            }
            // Practiced goals count too, so that a widget of goals only can be finished.
            return WidgetContent(
                remaining, rows, done, total, allDone = open.isEmpty() && done + practiced > 0,
            )
        }
    }
}
