import 'package:flutter/material.dart';

import '../../domain/settings.dart';
import '../../state/app_controller.dart';
import 'feedback.dart';
import 'formatting.dart';

/// Turns reminders on and asks for the system permission. Call only right
/// after the user asked for reminders, next to text that explains them.
Future<void> enableNotifications(BuildContext context) async {
  final controller = AppScope.read(context);
  await controller.updateSettings(
    (settings) => settings.copyWith(
      notificationMode: settings.notificationsEnabled
          ? settings.notificationMode
          : NotificationMode.normal,
      reminderInviteDismissed: true,
    ),
  );
  final allowed = await controller.native.requestNotificationPermission();
  if (allowed) {
    await controller.native.sync();
  } else if (context.mounted) {
    showMessage(
      context,
      context.l10n.notificationsBlocked,
      action: SnackBarAction(
        label: context.l10n.openSettings,
        onPressed: controller.native.openNotificationSettings,
      ),
    );
  }
}
