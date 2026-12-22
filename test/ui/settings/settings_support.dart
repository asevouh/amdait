import 'package:amdait/data/app_database.dart';
import 'package:amdait/state/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../ui_harness.dart';

/// The shared fake, with scripted answers and a record of the calls.
class FakeNative extends FakeNativeBridge {
  bool allowed = true;
  bool exact = true;
  int permissionRequests = 0;
  int settingsOpened = 0;
  String? fileToOpen;
  String? savedName;
  String? savedContent;

  @override
  Future<bool> areNotificationsAllowed() async => allowed;

  @override
  Future<bool> requestNotificationPermission() async {
    permissionRequests++;
    return allowed;
  }

  @override
  Future<void> openNotificationSettings() async => settingsOpened++;

  @override
  Future<bool> canScheduleExactAlarms() async => exact;

  @override
  Future<void> openExactAlarmSettings() async {}

  @override
  Future<bool> saveTextFile({
    required String suggestedName,
    required String content,
  }) async {
    savedName = suggestedName;
    savedContent = content;
    return true;
  }

  @override
  Future<String?> openTextFile() async => fileToOpen;
}

Future<AppController> openController(FakeNative native) async {
  sqfliteFfiInit();
  final db = await AppDatabase.open(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
  );
  addTearDown(db.close);
  final controller = AppController(
    database: db,
    native: native,
    clock: () => harnessNow,
  );
  await controller.initialize();
  return controller;
}
