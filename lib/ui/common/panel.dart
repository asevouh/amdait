import 'package:flutter/material.dart';

import '../../domain/task.dart';
import '../../theme/app_theme.dart';
import '../icons/task_icon.dart';

/// A filled, rounded area that keeps related content together.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.color = AppColors.surface,
    this.margin = EdgeInsets.zero,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(AppSpacing.panelRadius),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// A task's icon on a tile in the colour of its kind.
class TaskIconTile extends StatelessWidget {
  const TaskIconTile({
    super.key,
    required this.kind,
    this.iconKey,
    this.size = 32,
    this.dimmed = false,
  });

  final TaskKind kind;
  final String? iconKey;
  final double size;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.ofKind(kind);
    return Opacity(
      opacity: dimmed ? .5 : 1,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(size * .3),
        ),
        child: Icon(taskIcon(kind, iconKey), size: size * .6, color: color),
      ),
    );
  }
}
