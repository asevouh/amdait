import 'package:amdait/domain/task.dart';
import 'package:amdait/l10n/app_localizations.dart';
import 'package:amdait/l10n/app_localizations_ar.dart';
import 'package:amdait/state/app_controller.dart';
import 'package:amdait/ui/icons/icon_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui_harness.dart';
import 'settings_support.dart';

void main() {
  final AppLocalizations l10n = AppLocalizationsAr();
  ({String? key})? result;
  late AppController controller;

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    String? selected,
  }) async {
    result = null;
    controller = await openController(FakeNative());
    await pumpApp(
      tester,
      controller,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showIconPicker(
            context,
            kind: TaskKind.goal,
            selected: selected,
          ),
          child: const Text('open'),
        ),
      ),
      size: size,
      textScale: textScale,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('search ignores hamza and taa marbuta differences', (
    tester,
  ) async {
    await open(tester);
    // The keywords use other spellings than these queries.
    for (final (query, key) in [
      ('قرآن', 'menu_book'),
      ('صلاه', 'mosque'),
      ('أذكار', 'wb_twilight'),
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('icon-$key')), findsOneWidget, reason: query);
    }
    await tester.tap(find.byKey(const ValueKey('icon-wb_twilight')));
    await tester.pumpAndSettle();
    expect(result, (key: 'wb_twilight'));
    await closeApp(tester, controller);
  });

  testWidgets('shows that nothing matched', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'ززززز');
    await tester.pumpAndSettle();
    expect(find.text(l10n.iconsNoResults), findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('the default option returns a null key', (tester) async {
    await open(tester, selected: 'mosque');
    await tester.tap(find.text(l10n.iconsDefault));
    await tester.pumpAndSettle();
    expect(result, (key: null));
    await closeApp(tester, controller);
  });

  testWidgets('dismissing returns null and large text fits', (tester) async {
    await open(tester, size: const Size(320, 640), textScale: 2);
    expect(tester.takeException(), isNull);
    final cell = tester.getSize(find.byKey(const ValueKey('icon-mosque')));
    expect(cell.shortestSide, greaterThanOrEqualTo(48));
    await tester.tapAt(const Offset(10, 5));
    await tester.pumpAndSettle();
    expect(result, isNull);
    await closeApp(tester, controller);
  });
}
