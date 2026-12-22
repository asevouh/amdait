package com.asevouh.amdait

/** What one widget shows for its selected groups. */
data class WidgetContent(
    val remaining: List<TaskItem>,
    /** Rows of the list: open tasks and, unless the app hides them, finished ones. */
    val rows: List<TaskItem>,
    val done: Int,
    val total: Int,
) {
    /** Nothing is left because everything was done, not because nothing was scheduled. */
    val allDone get() = remaining.isEmpty() && done > 0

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
            val (completed, remaining) = included.partition { it.doneToday }
            val rows = when (snapshot.settings.completedDisplay) {
                "hidden" -> remaining
                "inPlace" -> included
                else -> remaining + completed
            }
            // A widget of goals only still tells a finished day from an empty one.
            return WidgetContent(remaining, rows, if (total == 0) practiced else done, total)
        }
    }
}
