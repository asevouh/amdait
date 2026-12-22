import 'dart:io';

import 'package:amdait/data/app_database.dart';
import 'package:amdait/l10n/app_localizations.dart';
import 'package:amdait/platform/native_bridge.dart';
import 'package:amdait/state/app_controller.dart';
import 'package:amdait/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Does nothing instead of talking to the Android side.
class FakeNativeBridge extends NativeBridge {
  @override
  Future<void> sync() async {}

  @override
  Future<bool> areNotificationsAllowed() async => true;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<bool> canScheduleExactAlarms() async => true;

  @override
  Future<void> openExactAlarmSettings() async {}

  @override
  Future<bool> saveTextFile({
    required String suggestedName,
    required String content,
  }) async => true;

  @override
  Future<String?> openTextFile() async => null;
}

/// The moment the controllers of [buildController] believe it is, unless told
/// otherwise: Monday 15 March 2027, noon.
final DateTime harnessNow = DateTime(2027, 3, 15, 12);

/// An initialized controller on a private in-memory database. Pass [clock] to
/// move time between operations.
///
/// Widget tests must end with [closeApp] so that no timer is left pending.
Future<AppController> buildController({
  DateTime? now,
  DateTime Function()? clock,
}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Without the isolate the database answers inside the fake async zone.
  final database = await AppDatabase.open(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
  );
  addTearDown(database.close);
  final controller = AppController(
    database: database,
    native: FakeNativeBridge(),
    clock: clock ?? () => now ?? harnessNow,
  );
  await controller.initialize();
  return controller;
}

bool _fontsLoaded = false;

Future<void> _loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(File(path).readAsBytesSync());

  final rubik = FontLoader('Rubik');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    rubik.addFont(read('assets/fonts/Rubik-$weight.ttf'));
  }
  await rubik.load();

  final sdk = Platform.environment['FLUTTER_ROOT'];
  if (sdk == null) return;
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      read('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
    );
  await icons.load();
}

/// Pumps [child] as the body of an Arabic, dark app around [controller].
Future<void> pumpApp(
  WidgetTester tester,
  AppController controller,
  Widget child, {
  Size size = const Size(412, 915),
  double textScale = 1,
}) async {
  await tester.runAsync(_loadFonts);
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      controller: controller,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.dark(),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Unmounts the app and stops the controller's timers.
Future<void> closeApp(WidgetTester tester, AppController controller) async {
  await tester.pumpWidget(const SizedBox());
  controller.dispose();
  await tester.pump(const Duration(seconds: 15));
}
