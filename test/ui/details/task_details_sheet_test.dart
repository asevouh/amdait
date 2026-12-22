import 'package:amdait/domain/day.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:amdait/domain/weekdays.dart';
import 'package:amdait/state/app_controller.dart';
import 'package:amdait/ui/details/month_calendar.dart';
import 'package:amdait/ui/details/task_details_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui_harness.dart';

/// Monday; the task starts two weeks earlier.
final Day today = Day.of(2027, 3, 15);
final Day start = Day.of(2027, 3, 1);

Finder cell(Day day) => find.byKey(ValueKey('calendar-day-${day.epoch}'));

CalendarDayState stateOf(WidgetTester tester, Day day) =>
    tester.widget<CalendarDayCell>(cell(day)).state;

/// A daily task created on [start], not due on Fridays, paused on 8 and 9
/// March and done on 10 to 12 March.
Future<(AppController, int)> dailyFixture() async {
  var now = start.toDateTime().add(const Duration(hours: 12));
  final controller = await buildController(clock: () => now);
  void goTo(Day day) => now = day.toDateTime().add(const Duration(hours: 12));

  final id = await controller.createTask(
    TaskDraft(
      kind: TaskKind.essential,
      title: 'قراءة ورد من القرآن',
      notes: 'بعد صلاة الفجر',
      weekdays: Weekdays.of([1, 2, 3, 4, 6, 7]),
      subtasks: const [
        SubtaskDraft(title: 'الحفظ'),
        SubtaskDraft(title: 'المراجعة'),
      ],
    ),
  );
  goTo(Day.of(2027, 3, 8));
  await controller.setPaused(id, true);
  goTo(Day.of(2027, 3, 10));
  await controller.setPaused(id, false);
  goTo(today);
  for (final day in [10, 11, 13]) {
    await controller.setDone(
      controller.taskById(id)!,
      true,
      day: Day.of(2027, 3, day),
    );
  }
  return (controller, id);
}

Future<void> open(
  WidgetTester tester,
  AppController controller,
  int id, {
  Size size = const Size(412, 915),
  double textScale = 1,
}) async {
  await pumpApp(
    tester,
    controller,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => showTaskDetails(context, id),
        child: const Text('open'),
      ),
    ),
    size: size,
    textScale: textScale,
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the status of each day', (tester) async {
    final (controller, id) = await dailyFixture();
    await open(tester, controller, id);

    expect(stateOf(tester, Day.of(2027, 3, 10)), CalendarDayState.done);
    expect(stateOf(tester, Day.of(2027, 3, 2)), CalendarDayState.missed);
    expect(stateOf(tester, Day.of(2027, 3, 12)), CalendarDayState.off);
    expect(stateOf(tester, Day.of(2027, 3, 8)), CalendarDayState.paused);
    expect(stateOf(tester, today), CalendarDayState.pending);
    expect(stateOf(tester, today.next), CalendarDayState.future);
    await closeApp(tester, controller);
  });

  testWidgets('tapping a missed day records it and updates the streak', (
    tester,
  ) async {
    final (controller, id) = await dailyFixture();
    await open(tester, controller, id);
    final task = controller.taskById(id)!;
    expect(controller.streakOf(task).current, 0);

    final missed = Day.of(2027, 3, 14);
    await tap(tester, cell(missed));

    expect(stateOf(tester, missed), CalendarDayState.done);
    expect(controller.streakOf(controller.taskById(id)!).current, 4);
    expect(find.text('4 🔥', findRichText: true), findsOneWidget);

    await tap(tester, cell(missed));
    expect(stateOf(tester, missed), CalendarDayState.missed);
    await closeApp(tester, controller);
  });

  testWidgets('future, off and paused days do not react', (tester) async {
    final (controller, id) = await dailyFixture();
    await open(tester, controller, id);
    final before = {...controller.completionsOf(id)};

    for (final day in [today.next, Day.of(2027, 3, 12), Day.of(2027, 3, 8)]) {
      await tap(tester, cell(day));
    }

    expect(controller.completionsOf(id), before);
    await closeApp(tester, controller);
  });

  testWidgets('no month after the current one or before the start', (
    tester,
  ) async {
    final (controller, id) = await dailyFixture();
    await open(tester, controller, id);

    IconButton button(IconData icon) =>
        tester.widget(find.widgetWithIcon(IconButton, icon));
    expect(button(Icons.chevron_left_rounded).onPressed, isNull);
    expect(button(Icons.chevron_right_rounded).onPressed, isNull);
    await closeApp(tester, controller);
  });

  testWidgets('a goal is practiced, undone and browsed back', (tester) async {
    final controller = await buildController();
    final id = await controller.createTask(
      const TaskDraft(kind: TaskKind.goal, title: 'تعلّم الخط العربي'),
    );
    await open(tester, controller, id);

    await tap(tester, find.text('مارست النشاط اليوم'));
    expect(controller.completionsOf(id), {today.epoch});
    expect(stateOf(tester, today), CalendarDayState.done);

    await tap(tester, find.text('سُجّلت ممارسة اليوم'));
    expect(controller.completionsOf(id), isEmpty);

    await tap(tester, cell(Day.of(2027, 3, 3)));
    expect(controller.completionsOf(id), {Day.of(2027, 3, 3).epoch});

    await tap(tester, find.byTooltip('الشهر السابق'));
    expect(cell(Day.of(2027, 2, 28)), findsOneWidget);
    await tap(tester, find.byTooltip('الشهر التالي'));

    await tap(tester, find.text('أكملت الهدف'));
    expect(controller.taskById(id)!.isCompleted, isTrue);
    expect(find.byType(MonthCalendar), findsNothing);
    await closeApp(tester, controller);
  });

  testWidgets('pausing and resuming', (tester) async {
    final (controller, id) = await dailyFixture();
    await open(tester, controller, id);

    await tap(tester, find.text('إيقاف مؤقت'));
    expect(controller.taskById(id)!.recurrence!.isPaused(today), isTrue);
    expect(stateOf(tester, today), CalendarDayState.paused);
    expect(find.text('متوقفة مؤقتًا'), findsOneWidget);

    await tap(tester, find.text('استئناف'));
    expect(controller.taskById(id)!.recurrence!.isPaused(today), isFalse);
    expect(stateOf(tester, today), CalendarDayState.pending);
    await closeApp(tester, controller);
  });

  testWidgets('ticking a subtask', (tester) async {
    final (controller, id) = await dailyFixture();
    await open(tester, controller, id);

    await tap(tester, find.text('الحفظ'));

    expect(controller.taskById(id)!.doneSubtasks, 1);
    await closeApp(tester, controller);
  });

  testWidgets('deleting closes the sheet and offers undo', (tester) async {
    final (controller, id) = await dailyFixture();
    await open(tester, controller, id);

    await tap(tester, find.text('حذف'));

    expect(find.byType(MonthCalendar), findsNothing);
    expect(controller.taskById(id), isNull);
    expect(find.text('تراجع'), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('closes itself when the task disappears', (tester) async {
    final (controller, id) = await dailyFixture();
    await open(tester, controller, id);

    await controller.deleteTask(id);
    await tester.pumpAndSettle();

    expect(find.byType(MonthCalendar), findsNothing);
    await closeApp(tester, controller);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(412, 915), 1.0),
  ]) {
    testWidgets('fits $size at text scale $scale', (tester) async {
      final (controller, id) = await dailyFixture();
      final goal = await controller.createTask(
        const TaskDraft(
          kind: TaskKind.goal,
          title: 'هدف بعنوان طويل جدًا يمتد على أكثر من سطر في الشاشة الصغيرة',
          subtasks: [SubtaskDraft(title: 'المرحلة الأولى من الطريق الطويل')],
        ),
      );
      await controller.setPracticed(controller.taskById(goal)!, true);

      for (final task in [id, goal]) {
        await open(tester, controller, task, size: size, textScale: scale);
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
      await closeApp(tester, controller);
    });
  }
}
