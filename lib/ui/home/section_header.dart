import 'package:flutter/material.dart';

import '../../domain/task.dart';
import '../../theme/app_theme.dart';
import '../common/formatting.dart';
import '../common/panel.dart';

/// Title row of a group. Tapping it folds the group; the plus adds to it.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    required this.collapsed,
    required this.onToggle,
    this.count,
    this.onAdd,
    this.trailing,
    this.kind,
    this.nested = false,
  });

  final String title;
  final bool collapsed;
  final VoidCallback onToggle;
  final String? count;
  final VoidCallback? onAdd;
  final Widget? trailing;

  /// Kind whose icon and colour identify the section. Null for the quieter
  /// groups that only list tasks of other days.
  final TaskKind? kind;

  /// Whether the section is part of a panel that has a title of its own.
  final bool nested;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            expanded: !collapsed,
            label: collapsed
                ? l10n.expandSection(title)
                : l10n.collapseSection(title),
            child: InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.touch,
                  ),
                  child: Row(
                    children: [
                      if (kind != null) ...[
                        TaskIconTile(kind: kind!, size: nested ? 24 : 30),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: ExcludeSemantics(
                          child: Text(
                            title,
                            style: kind != null && !nested
                                ? text.titleMedium
                                : text.titleSmall?.copyWith(
                                    color: kind == null
                                        ? AppColors.textSecondary
                                        : AppColors.ofKind(kind!),
                                  ),
                          ),
                        ),
                      ),
                      if (count != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 8),
                          child: CountBadge(count!),
                        ),
                      const SizedBox(width: 2),
                      AnimatedRotation(
                        // The chevron points to the text side when folded.
                        turns: collapsed ? .25 : 0,
                        duration: AppDurations.quick,
                        child: const Icon(
                          Icons.expand_more_rounded,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        ?trailing,
        if (onAdd != null)
          IconButton(
            onPressed: onAdd,
            tooltip: l10n.addToSection(title),
            icon: const Icon(Icons.add_rounded),
            constraints: const BoxConstraints.tightFor(
              width: AppSpacing.touch,
              height: AppSpacing.touch,
            ),
          ),
        const SizedBox(width: 4),
      ],
    );
  }
}

/// A short number next to a title.
class CountBadge extends StatelessWidget {
  const CountBadge(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(color: scheme.primary),
      ),
    );
  }
}
