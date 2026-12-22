import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:amdait/l10n/app_localizations.dart';
import 'package:amdait/l10n/app_localizations_ar.dart';
import 'package:amdait/ui/settings/library_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui_harness.dart';
import 'settings_support.dart';

void main() {
  final AppLocalizations l10n = AppLocalizationsAr();

  testWidgets('restores completed and archived tasks, with undo', (
    tester,
  ) async {
    final controller = await openController(FakeNative());
    final done = await controller.createTask(
      const TaskDraft(kind: TaskKind.oneTime, title: 'منجزة'),
    );
    final archived = await controller.createTask(
      const TaskDraft(kind: TaskKind.goal, title: 'مؤرشف'),
    );
    await controller.setDone(controller.taskById(done)!, true);
    await controller.setArchived(archived, true);
    await pumpApp(tester, controller, const LibraryScreen());

    await tester.tap(find.byTooltip(l10n.libraryRestore));
    await tester.pumpAndSettle();
    expect(controller.completedTasks, isEmpty);
    expect(find.text(l10n.libraryEmptyCompleted), findsOneWidget);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(controller.completedTasks, hasLength(1));

    await tester.tap(find.text(l10n.libraryArchived));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.libraryRestore));
    await tester.pumpAndSettle();
    expect(controller.archivedTasks, isEmpty);
    await closeApp(tester, controller);
  });

  testWidgets('deleting from the menu can be undone', (tester) async {
    final controller = await openController(FakeNative());
    final id = await controller.createTask(
      const TaskDraft(kind: TaskKind.oneTime, title: 'للحذف'),
    );
    await controller.setArchived(id, true);
    await pumpApp(
      tester,
      controller,
      const LibraryScreen(),
      size: const Size(320, 640),
      textScale: 2,
    );
    await tester.tap(find.text(l10n.libraryArchived));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.libraryDelete));
    await tester.pumpAndSettle();
    expect(controller.taskById(id), isNull);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(controller.taskById(id), isNotNull);
    expect(tester.takeException(), isNull);
    await closeApp(tester, controller);
  });
}
