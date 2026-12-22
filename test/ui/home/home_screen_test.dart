import 'package:amdait/data/quote_book.dart';
import 'package:amdait/domain/day.dart';
import 'package:amdait/domain/day_window.dart';
import 'package:amdait/domain/settings.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:amdait/state/app_controller.dart';
import 'package:amdait/ui/common/mark_control.dart';
import 'package:amdait/ui/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui_harness.dart';

const _home = HomeScreen(quotes: QuoteBook(['عبارة اليوم']));

Future<Task> _add(
  AppController controller,
  TaskKind kind,
  String title, {
  List<String> subtasks = const [],
}) async {
  final id = await controller.createTask(
    TaskDraft(
      kind: kind,
      title: title,
      subtasks: [for (final each in subtasks) SubtaskDraft(title: each)],
    ),
  );
  return controller.taskById(id)!;
}

void main() {
  testWidgets('first run shows no tasks and invites to add one', (
    tester,
  ) async {
    final controller = await buildController();
    await pumpApp(tester, controller, _home);
    expect(controller.hasTasks, isFalse);
    expect(find.text('ما الذي تودّ إنجازه؟'), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('adding inside a section creates a task of that kind', (
    tester,
  ) async {
    final controller = await buildController();
    await pumpApp(tester, controller, _home);
    await tester.tap(find.byTooltip('إضافة إلى المهام المسندة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'شراء كتاب');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.pumpAndSettle();

    expect(controller.board.oneTime.single.title, 'شراء كتاب');
    expect(find.text('شراء كتاب'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    await closeApp(tester, controller);
  });

  testWidgets('enter saves and keeps the editor open for the next task', (
    tester,
  ) async {
    final controller = await buildController();
    await pumpApp(tester, controller, _home);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    for (final title in ['الأولى', 'الثانية', 'الثالثة']) {
      await tester.enterText(find.byType(TextField).first, title);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
    }
    expect(controller.board.essential.map((task) => task.title), [
      'الأولى',
      'الثانية',
      'الثالثة',
    ]);
    expect(find.byType(FilledButton), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('subtasks can be typed one after another with enter', (
    tester,
  ) async {
    final controller = await buildController();
    await pumpApp(tester, controller, _home);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'دراسة');
    await tester.tap(find.text('المهام الفرعية'));
    await tester.pumpAndSettle();
    for (final title in ['أ', 'ب']) {
      await tester.enterText(find.byType(TextField).last, title);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }
    // The last one is typed but never confirmed.
    await tester.enterText(find.byType(TextField).last, 'ج');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.pumpAndSettle();

    expect(
      controller.board.essential.single.subtasks.map((each) => each.title),
      ['أ', 'ب', 'ج'],
    );
    await closeApp(tester, controller);
  });

  testWidgets('an empty title is refused and explained', (tester) async {
    final controller = await buildController();
    await pumpApp(tester, controller, _home);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب عنوانًا للمهمة'), findsOneWidget);
    expect(controller.hasTasks, isFalse);
    await closeApp(tester, controller);
  });

  testWidgets('closing with unsaved text asks first', (tester) async {
    final controller = await buildController();
    await pumpApp(tester, controller, _home);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'مسودة');
    await tester.pump();
    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('متابعة التعديل'));
    await tester.pumpAndSettle();
    expect(find.text('مسودة'), findsOneWidget);
    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تجاهل'));
    await tester.pumpAndSettle();
    expect(find.text('مسودة'), findsNothing);
    await closeApp(tester, controller);
  });

  testWidgets('marking a task records it, marking again reverts it', (
    tester,
  ) async {
    final controller = await buildController();
    final task = await _add(controller, TaskKind.essential, 'ورد');
    await pumpApp(tester, controller, _home);
    await tester.tap(find.bySemanticsLabel('تسجيل إنجاز ورد'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(controller.isDone(task), isTrue);
    expect(controller.streakOf(task).current, 1);
    await tester.tap(find.bySemanticsLabel('التراجع عن إنجاز ورد'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(controller.isDone(task), isFalse);
    await closeApp(tester, controller);
  });

  testWidgets('undo restores a finished one-time task with its subtasks', (
    tester,
  ) async {
    final controller = await buildController();
    var task = await _add(
      controller,
      TaskKind.oneTime,
      'مذكرة',
      subtasks: ['فصل 1', 'فصل 2'],
    );
    await controller.setSubtaskDone(task, task.subtasks.first, true);
    await pumpApp(tester, controller, _home);
    await tester.tap(find.bySemanticsLabel('تسجيل إنجاز مذكرة'));
    await tester.pumpAndSettle();
    task = controller.taskById(task.id)!;
    expect((task.isCompleted, task.doneSubtasks), (true, 2));
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    task = controller.taskById(task.id)!;
    expect((task.isCompleted, task.doneSubtasks), (false, 1));
    await closeApp(tester, controller);
  });

  testWidgets('dragging a handle reorders and turns off sorting by due day', (
    tester,
  ) async {
    final controller = await buildController();
    for (final title in ['أ', 'ب', 'ج']) {
      await _add(controller, TaskKind.oneTime, title);
    }
    await pumpApp(tester, controller, _home);
    await tester.tap(find.byTooltip('ترتيب المهام'));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.drag_handle_rounded).last),
    );
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(controller.board.oneTime.map((task) => task.title), ['ج', 'أ', 'ب']);
    expect(controller.settings.sortOneTimeByDue, isFalse);
    await closeApp(tester, controller);
  });

  testWidgets('a folded section stays folded after reloading', (tester) async {
    final controller = await buildController();
    await _add(controller, TaskKind.goal, 'هدف بعيد');
    await pumpApp(tester, controller, _home);
    await tester.tap(find.text('الأهداف طويلة المدى'));
    await tester.pumpAndSettle();
    expect(find.text('هدف بعيد'), findsNothing);
    expect(controller.settings.collapsedSections, {'goals'});
    expect(AppSettings.fromMap(controller.settings.toMap()).collapsedSections, {
      'goals',
    });
    await closeApp(tester, controller);
  });

  testWidgets('the list renews itself when midnight passes while open', (
    tester,
  ) async {
    var now = DateTime(2027, 3, 15, 23, 59);
    final controller = await buildController(clock: () => now);
    final task = await _add(controller, TaskKind.essential, 'ورد');
    await controller.setDone(task, true);
    await pumpApp(tester, controller, _home);
    expect(find.text('الاثنين'), findsOneWidget);
    now = DateTime(2027, 3, 16, 0, 0, 1);
    await tester.pump(const Duration(seconds: 62));
    await tester.pumpAndSettle();
    expect(controller.today, Day.of(2027, 3, 16));
    expect(find.text('الثلاثاء'), findsOneWidget);
    expect(find.bySemanticsLabel('تسجيل إنجاز ورد'), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('phrases can be hidden', (tester) async {
    final controller = await buildController();
    await pumpApp(tester, controller, _home);
    expect(find.text('عبارة اليوم'), findsOneWidget);
    await controller.updateSettings((s) => s.copyWith(showQuotes: false));
    await tester.pumpAndSettle();
    expect(find.text('عبارة اليوم'), findsNothing);
    await closeApp(tester, controller);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 2.0),
    (const Size(360, 740), 1.3),
    (const Size(800, 1280), 1.0),
    (const Size(915, 412), 1.0),
  ]) {
    testWidgets('fits a $size screen at text scale $scale', (tester) async {
      final controller = await buildController();
      const long = 'مهمة ذات عنوان طويل جدًا يمتد على أكثر من سطر واحد';
      for (final kind in TaskKind.values) {
        await _add(controller, kind, long, subtasks: ['$long 1', '$long 2']);
      }
      await pumpApp(tester, controller, _home, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('خيارات أكثر'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await closeApp(tester, controller);
    });
  }

  testWidgets('a goal is finished from its details only and can be reopened', (
    tester,
  ) async {
    final controller = await buildController();
    final id = await controller.createTask(
      const TaskDraft(kind: TaskKind.goal, title: 'LaTeX'),
    );
    await pumpApp(tester, controller, _home);
    expect(find.byIcon(Icons.done_all_rounded), findsNothing);
    await tester.tap(find.text('LaTeX'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أكملت الهدف'));
    await tester.pumpAndSettle();
    expect(controller.taskById(id)!.isCompleted, isTrue);
    // Finishing is not the same as practicing.
    expect(controller.completionsOf(id), isEmpty);

    await tester.tap(find.byType(SnackBarAction));
    await tester.pumpAndSettle();
    expect(controller.taskById(id)!.isCompleted, isFalse);
    await closeApp(tester, controller);
  });

  testWidgets('a task outside its time asks before it is done', (tester) async {
    // The harness clock stands at noon.
    final controller = await buildController();
    final id = await controller.createTask(
      const TaskDraft(
        kind: TaskKind.essential,
        title: 'Later',
        window: DayWindow(start: 16 * 60, end: 18 * 60),
      ),
    );
    await pumpApp(tester, controller, _home);
    expect(find.text('تبدأ 4:00 م'), findsOneWidget);
    final target = find.byType(MarkControl).first;

    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(find.text('لم يبدأ وقتها بعد'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(controller.completionsOf(id), isEmpty);

    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الإنجاز'));
    await tester.pumpAndSettle();
    expect(controller.completionsOf(id), hasLength(1));
    await closeApp(tester, controller);
  });

  testWidgets('a window opens and closes while the app is open', (
    tester,
  ) async {
    var now = harnessNow;
    final controller = await buildController(clock: () => now);
    await controller.createTask(
      const TaskDraft(
        kind: TaskKind.flexible,
        title: 'Timed',
        window: DayWindow(start: 12 * 60 + 1, end: 12 * 60 + 2),
      ),
    );
    await pumpApp(tester, controller, _home);
    expect(find.text('تبدأ 12:01 م'), findsOneWidget);

    now = now.add(const Duration(seconds: 61));
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.text('حتى 12:02 م'), findsOneWidget);
    await tester.tap(find.byType(MarkControl).first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.byType(MarkControl).first);
    await tester.pumpAndSettle();

    now = now.add(const Duration(seconds: 61));
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.text('انتهى وقتها 12:02 م'), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('a daily task has no time until one is set', (tester) async {
    final controller = await buildController();
    await pumpApp(tester, controller, _home);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('بلا وقت محدد'), findsOneWidget);
    expect(find.textContaining('12:00'), findsNothing);
    expect(find.textContaining('11:59'), findsNothing);

    await tester.tap(find.text('وقت بداية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حسنًا'));
    await tester.pumpAndSettle();
    expect(find.textContaining('من '), findsOneWidget);
    // The other bound stays unset.
    expect(find.text('وقت نهاية'), findsOneWidget);

    await tester.tap(find.byTooltip('إزالة وقت البداية'));
    await tester.pumpAndSettle();
    expect(find.text('وقت بداية'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Plain');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.pumpAndSettle();
    expect(controller.board.essential.single.window.isUnset, isTrue);
    await closeApp(tester, controller);
  });
}
