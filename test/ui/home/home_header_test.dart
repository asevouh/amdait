import 'dart:ui' as ui;

import 'package:amdait/data/quote_book.dart';
import 'package:amdait/domain/task.dart';
import 'package:amdait/domain/task_draft.dart';
import 'package:amdait/theme/app_theme.dart';
import 'package:amdait/ui/home/home_header.dart';
import 'package:amdait/ui/home/home_screen.dart';
import 'package:amdait/ui/home/splash_icon_button.dart';
import 'package:amdait/ui/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui_harness.dart';

void main() {
  testWidgets('the bar fills from the right whichever task is done first', (
    tester,
  ) async {
    final controller = await buildController();
    await controller.createTask(
      const TaskDraft(kind: TaskKind.essential, title: 'A'),
    );
    final flexible = await controller.createTask(
      const TaskDraft(kind: TaskKind.flexible, title: 'B'),
    );
    await controller.setDone(controller.taskById(flexible)!, true);
    final boundary = GlobalKey();
    await pumpApp(
      tester,
      controller,
      Scaffold(
        body: RepaintBoundary(
          key: boundary,
          child: const HomeHeader(quote: null, actions: []),
        ),
      ),
    );

    final bar = tester.getRect(
      find
          .descendant(
            of: find.byType(TweenAnimationBuilder<Offset>),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final origin = render.localToGlobal(Offset.zero);
    late Color Function(Offset) pixel;
    await tester.runAsync(() async {
      final image = await render.toImage();
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      pixel = (position) {
        final at = position - origin;
        final offset = (at.dy.floor() * image.width + at.dx.floor()) * 4;
        return Color.fromARGB(
          data.getUint8(offset + 3),
          data.getUint8(offset),
          data.getUint8(offset + 1),
          data.getUint8(offset + 2),
        );
      };
    });
    final quarter = Offset(bar.width / 4, 0);
    expect(pixel(bar.center + quarter), AppColors.flexible);
    expect(pixel(bar.center - quarter), isNot(AppColors.flexible));
    await closeApp(tester, controller);
  });

  testWidgets('the gear splashes and opens the settings once', (tester) async {
    final gear = find.byIcon(Icons.settings_rounded);
    final controller = await buildController();
    await pumpApp(tester, controller, HomeScreen(quotes: QuoteBook(['A'])));
    await tester.tap(gear);
    await tester.tap(gear);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(gear, findsOneWidget);
    await closeApp(tester, controller);
  });

  testWidgets('the arrange button splashes and acts at once', (tester) async {
    final button = find.widgetWithIcon(
      SplashIconButton,
      Icons.swap_vert_rounded,
    );
    final controller = await buildController();
    await controller.createTask(
      const TaskDraft(kind: TaskKind.essential, title: 'A'),
    );
    await pumpApp(tester, controller, HomeScreen(quotes: QuoteBook(['A'])));
    await tester.tap(button);
    await tester.pump();
    expect(find.byIcon(Icons.drag_handle_rounded), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_handle_rounded), findsNothing);
    await closeApp(tester, controller);
  });
}
