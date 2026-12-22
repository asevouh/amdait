import 'package:flutter/material.dart';

import '../../domain/task.dart';
import 'icon_catalog.dart';

/// The icon chosen for a task, or the default of its kind.
IconData taskIcon(TaskKind kind, String? key) =>
    iconForKey(key) ?? defaultIcon(kind);

IconData defaultIcon(TaskKind kind) => switch (kind) {
  TaskKind.essential => Icons.brightness_5_rounded,
  TaskKind.flexible => Icons.eco_rounded,
  TaskKind.oneTime => Icons.push_pin_rounded,
  TaskKind.goal => Icons.flag_rounded,
};

/// Every icon a task can have, for the native side.
Map<String, int> iconCodePoints() => {
  for (final kind in TaskKind.values)
    'default:${kind.name}': defaultIcon(kind).codePoint,
  for (final icons in iconCatalog.values)
    for (final entry in icons) entry.key: entry.icon.codePoint,
};
