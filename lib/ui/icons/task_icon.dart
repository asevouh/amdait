import 'package:flutter/material.dart';

import '../../domain/task.dart';
import 'icon_catalog.dart';

/// The icon chosen for a task, or the default of its kind.
IconData taskIcon(TaskKind kind, String? key) =>
    iconForKey(key) ??
    switch (kind) {
      TaskKind.essential => Icons.brightness_5_rounded,
      TaskKind.flexible => Icons.eco_rounded,
      TaskKind.oneTime => Icons.push_pin_rounded,
      TaskKind.goal => Icons.flag_rounded,
    };
