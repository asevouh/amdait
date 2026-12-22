import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/day.dart';
import '../../theme/app_theme.dart';
import '../common/formatting.dart';

/// What happened, or was expected, on a day of a calendar.
enum CalendarDayState {
  done,
  missed,
  pending,
  off,
  paused,

  /// A past day with nothing expected and nothing recorded.
  idle,
  future,
}

/// A month grid that shows one [CalendarDayState] per day. Each state has its
/// own shape, so none of them depends on colour alone.
class MonthCalendar extends StatefulWidget {
  const MonthCalendar({
    super.key,
    required this.today,
    required this.firstDay,
    required this.firstWeekday,
    required this.stateOf,
    required this.stateLabel,
    required this.canTap,
    required this.onTap,
    required this.legend,
    this.hint,
  });

  final Day today;

  /// No month before the one of this day can be reached.
  final Day firstDay;

  /// ISO weekday of the first column.
  final int firstWeekday;
  final CalendarDayState Function(Day day) stateOf;

  /// Name of a state, for screen readers and the legend.
  final String Function(CalendarDayState state) stateLabel;
  final bool Function(Day day) canTap;
  final ValueChanged<Day> onTap;

  /// States explained under the grid, besides today.
  final List<CalendarDayState> legend;
  final String? hint;

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  /// Months back from the current one.
  int _back = 0;

  Day _monthStart(int back) =>
      Day.of(widget.today.year, widget.today.month - back, 1);

  int get _maxBack {
    final first = widget.firstDay;
    final months =
        (widget.today.year - first.year) * 12 +
        widget.today.month -
        first.month;
    return months < 0 ? 0 : months;
  }

  void _step(int delta) {
    final next = (_back + delta).clamp(0, _maxBack);
    if (next != _back) setState(() => _back = next);
  }

  void _onSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 200) return;
    // Like pages: newer months lie where reading continues.
    final towardsNewer = Directionality.of(context) == TextDirection.rtl
        ? velocity > 0
        : velocity < 0;
    _step(towardsNewer ? -1 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final back = _back.clamp(0, _maxBack);
    final month = _monthStart(back);
    final length = _monthStart(back - 1) - month;
    final leading = (month.weekday - widget.firstWeekday) % 7;
    final rows = (leading + length + 6) ~/ 7;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: _onSwipe,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Both chevrons mirror themselves in right-to-left layouts.
              IconButton(
                onPressed: back < _maxBack ? () => _step(1) : null,
                tooltip: context.l10n.calendarPreviousMonth,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  Dates.monthYear(context, month),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                onPressed: back > 0 ? () => _step(-1) : null,
                tooltip: context.l10n.calendarNextMonth,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // The grid has a fixed geometry, so its digits stop growing before
          // they would collide.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              children: [
                _weekdayHeader(context),
                for (var row = 0; row < rows; row++)
                  Row(
                    children: [
                      for (var column = 0; column < 7; column++)
                        Expanded(
                          child: _cell(
                            context,
                            month,
                            row * 7 + column - leading,
                            length,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _legend(context),
          if (widget.hint case final hint?) ...[
            const SizedBox(height: 8),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _weekdayHeader(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: AppColors.textTertiary);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: _weekdayInitial(
                context,
                (widget.firstWeekday - 1 + i) % 7 + 1,
                style,
              ),
            ),
        ],
      ),
    );
  }

  Widget _weekdayInitial(BuildContext context, int weekday, TextStyle? style) =>
      Text(
        Dates.weekdayInitial(context, weekday),
        semanticsLabel: Dates.weekdayName(context, weekday),
        textAlign: TextAlign.center,
        style: style,
      );

  Widget _cell(BuildContext context, Day month, int index, int length) {
    if (index < 0 || index >= length) {
      return const SizedBox(height: _cellHeight);
    }
    final day = month + index;
    final state = widget.stateOf(day);
    final isToday = day == widget.today;
    final tappable = widget.canTap(day);
    return CalendarDayCell(
      key: ValueKey('calendar-day-${day.epoch}'),
      number: day.dayOfMonth,
      state: state,
      isToday: isToday,
      semanticLabel: [
        Dates.dayMonth(context, day),
        if (isToday) context.l10n.today,
        widget.stateLabel(state),
      ].join('، '),
      onTap: tappable
          ? () {
              HapticFeedback.selectionClick();
              widget.onTap(day);
            }
          : null,
    );
  }

  Widget _legend(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    Widget entry(CalendarDayState state, String label, {bool today = false}) =>
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: SizedBox.square(
                dimension: 18,
                child: _DayMark(state: state, isToday: today),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: style)),
          ],
        );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 6,
      children: [
        for (final state in widget.legend)
          entry(state, widget.stateLabel(state)),
        entry(CalendarDayState.idle, context.l10n.today, today: true),
      ],
    );
  }
}

const double _cellHeight = 44;

/// One day of a [MonthCalendar].
class CalendarDayCell extends StatelessWidget {
  const CalendarDayCell({
    super.key,
    required this.number,
    required this.state,
    required this.isToday,
    required this.semanticLabel,
    this.onTap,
  });

  final int number;
  final CalendarDayState state;
  final bool isToday;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: onTap != null,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: _cellHeight / 2,
      child: SizedBox(
        height: _cellHeight,
        child: Center(
          child: SizedBox.square(
            dimension: 36,
            child: _DayMark(state: state, isToday: isToday, number: number),
          ),
        ),
      ),
    ),
  );
}

/// The drawing of a state, shared by the grid and the legend. Without a
/// [number] it is a legend swatch.
class _DayMark extends StatelessWidget {
  const _DayMark({required this.state, required this.isToday, this.number});

  final CalendarDayState state;
  final bool isToday;
  final int? number;

  @override
  Widget build(BuildContext context) {
    final filled = state == CalendarDayState.done;
    final color = switch (state) {
      CalendarDayState.done => AppColors.onAccent,
      CalendarDayState.missed ||
      CalendarDayState.pending ||
      CalendarDayState.idle => AppColors.text,
      CalendarDayState.off ||
      CalendarDayState.paused => AppColors.textTertiary.withValues(alpha: .75),
      CalendarDayState.future => AppColors.textTertiary.withValues(alpha: .4),
    };

    final border = isToday
        // A done day is already filled with the accent, so its today ring
        // needs a gap to stay visible.
        ? Border.all(
            color: filled
                ? AppColors.text
                : Theme.of(context).colorScheme.primary,
            width: 2,
          )
        : state == CalendarDayState.missed
        ? Border.all(color: AppColors.textTertiary.withValues(alpha: .65))
        : null;

    // Swatches are too small for a digit: states told apart by the digit's
    // dimming use a dot instead.
    final dot =
        number == null &&
        !isToday &&
        (state == CalendarDayState.off || state == CalendarDayState.future);

    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? Theme.of(context).colorScheme.primary : null,
              border: border,
            ),
          ),
        ),
        if (number != null)
          Text(
            '$number',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              height: 1.2,
              color: color,
              fontWeight: isToday
                  ? FontWeight.w700
                  : filled
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          )
        else if (dot)
          CircleAvatar(radius: 2.5, backgroundColor: color),
        if (state == CalendarDayState.paused)
          Positioned(
            bottom: number == null ? null : 4,
            child: Container(
              width: 10,
              height: 2,
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }
}
