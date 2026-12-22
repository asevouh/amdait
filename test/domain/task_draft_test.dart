import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:amdait/domain/weekdays.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/builders.dart';

void main() {
  DraftError? validate(TaskDraft draft) => draft.validate(today: monday);

  test('rejects a blank title', () {
    expect(
      validate(const TaskDraft(kind: TaskKind.goal, title: '  \n ')),
      DraftError.emptyTitle,
    );
  });

  test('requires a weekday for daily tasks only', () {
    TaskDraft draft(TaskKind kind) =>
        TaskDraft(kind: kind, title: 'a', weekdays: const Weekdays(0));
    expect(validate(draft(TaskKind.essential)), DraftError.noWeekdays);
    expect(validate(draft(TaskKind.flexible)), DraftError.noWeekdays);
    expect(validate(draft(TaskKind.oneTime)), isNull);
  });

  test('rejects an end day before the start day, which defaults to today', () {
    TaskDraft draft({int? start, required int end}) => TaskDraft(
      kind: TaskKind.essential,
      title: 'a',
      startDay: start == null ? null : monday + start,
      endDay: monday + end,
    );
    expect(validate(draft(end: -1)), DraftError.endBeforeStart);
    expect(validate(draft(end: 0)), isNull);
    expect(validate(draft(start: 3, end: 2)), DraftError.endBeforeStart);
    expect(validate(draft(start: 3, end: 3)), isNull);
  });

  test('rejects a due day before the start of a one-time task', () {
    TaskDraft draft(int due) => TaskDraft(
      kind: TaskKind.oneTime,
      title: 'a',
      startDay: monday,
      dueDay: monday + due,
    );
    expect(validate(draft(-1)), DraftError.dueBeforeStart);
    expect(validate(draft(0)), isNull);
  });

  test('duplicating keeps the content but not ids or dates', () {
    final copy = TaskDraft(
      kind: TaskKind.oneTime,
      title: 'Title',
      icon: 'book',
      notes: 'Notes',
      startDay: monday,
      dueDay: monday + 2,
      endDay: monday + 3,
      weekdays: const Weekdays(5),
      reminderDaysBefore: 1,
      reminderMinutes: 600,
      showStreak: false,
      subtasks: const [SubtaskDraft(id: 7, title: 'Step')],
    ).duplicated();
    expect(
      (copy.kind, copy.title, copy.icon, copy.notes, copy.showStreak),
      (TaskKind.oneTime, 'Title', 'book', 'Notes', false),
    );
    expect(copy.weekdays, const Weekdays(5));
    expect((copy.startDay, copy.dueDay, copy.endDay), (null, null, null));
    expect((copy.reminderDaysBefore, copy.reminderMinutes), (null, null));
    expect(copy.subtasks.single.id, isNull);
    expect(copy.subtasks.single.title, 'Step');
  });
}
