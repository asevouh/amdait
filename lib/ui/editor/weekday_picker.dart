import 'package:flutter/material.dart';

import '../../domain/weekdays.dart';
import '../../theme/app_theme.dart';
import '../common/formatting.dart';

/// Seven toggles in one row, starting from the user's first weekday.
class WeekdayPicker extends StatelessWidget {
  const WeekdayPicker({
    super.key,
    required this.value,
    required this.firstWeekday,
    required this.onChanged,
  });

  final Weekdays value;
  final int firstWeekday;
  final ValueChanged<Weekdays> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var offset = 0; offset < 7; offset++)
        Expanded(child: _toggle(context, (firstWeekday - 1 + offset) % 7 + 1)),
    ],
  );

  Widget _toggle(BuildContext context, int weekday) {
    final selected = value.contains(weekday);
    return Semantics(
      label: Dates.weekdayName(context, weekday),
      selected: selected,
      button: true,
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => onChanged(value.toggled(weekday)),
        radius: 24,
        child: SizedBox(
          height: AppSpacing.touch,
          child: Center(
            child: AnimatedContainer(
              duration: AppDurations.quick,
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? Theme.of(context).colorScheme.primaryContainer
                    : null,
              ),
              child: FittedBox(
                child: Text(
                  Dates.weekdayInitial(context, weekday),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: selected
                        ? Theme.of(context).colorScheme.primary
                        : AppColors.textTertiary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
