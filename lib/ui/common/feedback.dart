import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import 'formatting.dart';

/// Shows [message] with an undo button that reverts the last operation.
void showUndoMessage(BuildContext context, String message, Undo undo) =>
    showMessage(
      context,
      message,
      action: SnackBarAction(label: context.l10n.undo, onPressed: undo),
    );

void showMessage(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
        action: action,
        duration: const Duration(seconds: 4),
        // Snack bars with an action would otherwise stay until dismissed.
        persist: false,
      ),
    );
}

/// Returns true if the user confirmed.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = true,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancelLabel ?? context.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: destructive
                ? TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  )
                : null,
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ??
    false;
