import 'package:flutter/services.dart';

/// Access to the Android code in `android/app/src/main/kotlin`.
class NativeBridge {
  NativeBridge() {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'dataChanged':
          onDataChanged?.call();
        case 'dateChanged':
          onDateChanged?.call();
      }
    });
  }

  static const MethodChannel _channel = MethodChannel('amdait/native');

  /// Called after the widget or a notification action changed the database.
  VoidCallback? onDataChanged;

  /// Called when the system date, time or time zone changes.
  VoidCallback? onDateChanged;

  /// Re-reads the database natively to refresh the widgets, the visible
  /// notifications and the next alarm. Call after every write.
  Future<void> sync() => _channel.invokeMethod('sync');

  /// Hands over the code points of the task icons, so that notifications and
  /// widgets can draw them from the bundled icon font.
  Future<void> setIcons(Map<String, int> codePoints) =>
      _channel.invokeMethod('setIcons', codePoints);

  /// Whether the system currently lets the app show notifications.
  Future<bool> areNotificationsAllowed() async =>
      await _channel.invokeMethod<bool>('areNotificationsAllowed') ?? false;

  /// Shows the system permission dialog when it is still available and
  /// returns whether notifications are allowed afterwards.
  Future<bool> requestNotificationPermission() async =>
      await _channel.invokeMethod<bool>('requestNotificationPermission') ??
      false;

  Future<void> openNotificationSettings() =>
      _channel.invokeMethod('openNotificationSettings');

  /// Whether reminders can fire at the exact minute instead of being
  /// deferred by the system to save battery.
  Future<bool> canScheduleExactAlarms() async =>
      await _channel.invokeMethod<bool>('canScheduleExactAlarms') ?? true;

  Future<void> openExactAlarmSettings() =>
      _channel.invokeMethod('openExactAlarmSettings');

  /// Lets the user choose where to save [content]. Returns false when
  /// cancelled.
  Future<bool> saveTextFile({
    required String suggestedName,
    required String content,
  }) async =>
      await _channel.invokeMethod<bool>('saveTextFile', {
        'name': suggestedName,
        'content': content,
      }) ??
      false;

  /// Lets the user choose a file and returns its text, or null when
  /// cancelled.
  Future<String?> openTextFile() =>
      _channel.invokeMethod<String>('openTextFile');
}
