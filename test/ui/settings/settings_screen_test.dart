import 'dart:convert';

import 'package:amdait/domain/settings.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:amdait/l10n/app_localizations.dart';
import 'package:amdait/l10n/app_localizations_ar.dart';
import 'package:amdait/ui/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui_harness.dart';
import 'settings_support.dart';

void main() {
  final AppLocalizations l10n = AppLocalizationsAr();
  late FakeNative native;

  setUp(() => native = FakeNative());

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(find.text(text), 200);
    // Rows of one panel are built together, also while still off screen.
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('the snooze length can be chosen', (tester) async {
    final controller = await openController(native);
    await pumpApp(tester, controller, const SettingsScreen());
    expect(controller.settings.snoozeMinutes, 60);
    await tapText(tester, '10 دقائق');
    expect(controller.settings.snoozeMinutes, 10);
    await closeApp(tester, controller);
  });

  testWidgets('choosing a mode asks for the permission', (tester) async {
    final controller = await openController(native);
    await pumpApp(tester, controller, const SettingsScreen());

    await tapText(tester, l10n.settingsModeSilent);

    expect(controller.settings.notificationMode, NotificationMode.silent);
    expect(native.permissionRequests, 1);
    expect(find.text(l10n.notificationsBlocked), findsNothing);

    await tapText(tester, l10n.settingsModeOff);
    expect(native.permissionRequests, 1);
    await closeApp(tester, controller);
  });

  testWidgets('a refused permission keeps the mode and offers the settings', (
    tester,
  ) async {
    native.allowed = false;
    final controller = await openController(native);
    await pumpApp(tester, controller, const SettingsScreen());

    await tapText(tester, l10n.settingsModeNormal);

    expect(controller.settings.notificationMode, NotificationMode.normal);
    expect(find.text(l10n.notificationsBlocked), findsOneWidget);
    await tapText(tester, l10n.openSettings);
    expect(native.settingsOpened, 1);

    // Allowed in the system settings, then back to the app.
    native.allowed = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(l10n.notificationsBlocked), findsNothing);
    await closeApp(tester, controller);
  });

  testWidgets('export saves a dated JSON file', (tester) async {
    final controller = await openController(native);
    await controller.createTask(
      const TaskDraft(kind: TaskKind.oneTime, title: 'مهمة'),
    );
    await pumpApp(tester, controller, const SettingsScreen());

    await tapText(tester, l10n.backupExport);

    expect(native.savedName, 'amdait-backup-2027-03-15.json');
    final root = jsonDecode(native.savedContent!) as Map<String, dynamic>;
    expect((root['data'] as Map)['tasks'], hasLength(1));
    expect(find.text(l10n.backupExported), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('a damaged file is reported and changes nothing', (tester) async {
    final controller = await openController(native);
    await controller.createTask(
      const TaskDraft(kind: TaskKind.oneTime, title: 'باقية'),
    );
    final backup = await controller.exportBackup();
    native.fileToOpen = backup.replaceFirst('باقية', 'تالفة');
    await pumpApp(tester, controller, const SettingsScreen());

    await tapText(tester, l10n.backupImport);

    expect(find.text(l10n.backupCorrupted), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(controller.board.oneTime.single.title, 'باقية');

    native.fileToOpen = 'not json';
    await tapText(tester, l10n.backupImport);
    expect(find.text(l10n.backupNotABackup), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('import replaces the data only after confirmation', (
    tester,
  ) async {
    final controller = await openController(native);
    final first = await controller.createTask(
      const TaskDraft(kind: TaskKind.oneTime, title: 'من النسخة'),
    );
    native.fileToOpen = await controller.exportBackup();
    await controller.deleteTask(first);
    await controller.createTask(
      const TaskDraft(kind: TaskKind.oneTime, title: 'جديدة'),
    );
    await pumpApp(tester, controller, const SettingsScreen());

    await tapText(tester, l10n.backupImport);
    expect(find.textContaining(l10n.backupTaskCount(1)), findsOneWidget);
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(controller.board.oneTime.single.title, 'جديدة');

    await tapText(tester, l10n.backupImport);
    await tester.tap(find.text(l10n.backupReplace));
    await tester.pumpAndSettle();
    expect(controller.board.oneTime.single.title, 'من النسخة');
    expect(find.text(l10n.backupRestored), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('fits a narrow screen with very large text', (tester) async {
    native
      ..allowed = false
      ..exact = false;
    final controller = await openController(native);
    await controller.updateSettings(
      (s) => s.copyWith(notificationMode: NotificationMode.normal),
    );
    await pumpApp(
      tester,
      controller,
      const SettingsScreen(),
      size: const Size(320, 640),
      textScale: 2,
    );
    await tester.scrollUntilVisible(find.text(l10n.backupLocalNote), 250);
    expect(tester.takeException(), isNull);
    await closeApp(tester, controller);
  });
}
