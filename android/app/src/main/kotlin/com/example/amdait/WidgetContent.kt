package com.example.amdait

/** What one widget shows for its selected groups. */
data class WidgetContent(val remaining: List<TaskItem>, val done: Int, val total: Int) {
    /** Nothing is left because everything was done, not because nothing was scheduled. */
    val allDone get() = remaining.isEmpty() && done > 0

    companion object {
        fun of(snapshot: Snapshot, groups: Set<TaskKind>): WidgetContent {
            val today = snapshot.today.toEpochDay()
            val remaining = mutableListOf<TaskItem>()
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
                    if (!task.doneToday) remaining += task
                }
            }
            // A widget of goals only still tells a finished day from an empty one.
            return WidgetContent(remaining, if (total == 0) practiced else done, total)
        }
    }
}
