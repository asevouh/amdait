import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../common/formatting.dart';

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
    this.prominent = false,
  });

  final String title;
  final bool collapsed;
  final VoidCallback onToggle;
  final String? count;
  final VoidCallback? onAdd;
  final Widget? trailing;

  /// Main sections are larger than the groups nested in them.
  final bool prominent;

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
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.page,
                  end: 8,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.touch,
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        child: ExcludeSemantics(
                          child: Text(
                            title,
                            style: prominent
                                ? text.titleMedium
                                : text.titleSmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                          ),
                        ),
                      ),
                      if (count != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 8),
                          child: Text(
                            count!,
                            style: text.labelMedium?.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ),
                      const SizedBox(width: 2),
                      AnimatedRotation(
                        // The chevron points to the text side when folded.
                        turns: collapsed ? .25 : 0,
                        duration: AppDurations.quick,
                        child: const Icon(
                          Icons.expand_more_rounded,
                          size: 20,
                          color: AppColors.textTertiary,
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
        const SizedBox(width: 8),
      ],
    );
  }
}
