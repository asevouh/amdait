import 'package:flutter/material.dart';

import '../../domain/day_board.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../common/formatting.dart';
import '../common/panel.dart';

/// Date, phrase of the day and today's progress.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.quote, required this.actions});

  final String? quote;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final board = controller.board;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.page,
        12,
        AppSpacing.page,
        8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.appName,
                  style: text.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              // Aligns the icons, not their touch targets, with the margin.
              Transform.translate(
                offset: Offset(
                  Directionality.of(context) == TextDirection.rtl ? -12 : 12,
                  0,
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: actions),
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                Dates.weekday(context, controller.today),
                style: text.headlineMedium,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  Dates.dayMonth(context, controller.today),
                  style: text.bodyLarge?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (quote != null || board.dailyTotal > 0)
            Panel(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(16),
              color: AppColors.tint(
                AppColors.accent,
                AppColors.background,
                .16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  if (quote != null) Text(quote!, style: text.bodyLarge),
                  if (board.dailyTotal > 0) _DayProgress(board: board),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DayProgress extends StatelessWidget {
  const _DayProgress({required this.board});

  final DayBoard board;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (done, total) = (board.dailyDone, board.dailyTotal);
    final complete = done == total;
    return Semantics(
      label: l10n.dailyProgressLabel(done, total),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          TweenAnimationBuilder<Offset>(
            // Both counts move together, so they travel as one value.
            tween: Tween(
              end: Offset(
                board.essentialDone.toDouble(),
                board.flexibleDone.toDouble(),
              ),
            ),
            duration: AppDurations.medium,
            curve: Curves.easeOut,
            builder: (context, value, _) => CustomPaint(
              size: const Size(double.infinity, 8),
              painter: _SegmentsPainter(
                essentialDone: value.dx,
                flexibleDone: value.dy,
                total: total,
                direction: Directionality.of(context),
              ),
            ),
          ),
          Text(
            complete ? l10n.dailyAllDone : l10n.dailyProgress(done, total),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: complete
                  ? Theme.of(context).colorScheme.primary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// One segment per task. Whatever is done fills the bar without gaps from the
/// reading start: essential tasks first, then flexible ones in their colour.
class _SegmentsPainter extends CustomPainter {
  const _SegmentsPainter({
    required this.essentialDone,
    required this.flexibleDone,
    required this.total,
    required this.direction,
  });

  final double essentialDone;
  final double flexibleDone;
  final int total;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    // Past this many tasks segments get too thin to read.
    final segments = total <= 12 ? total : 1;
    final gap = segments == 1 ? 0.0 : 4.0;
    final width = (size.width - gap * (segments - 1)) / segments;
    final radius = Radius.circular(size.height / 2);
    final perSegment = total / segments;
    final parts = [
      (0.0, essentialDone, AppColors.essential),
      (essentialDone, essentialDone + flexibleDone, AppColors.flexible),
    ];
    for (var i = 0; i < segments; i++) {
      final left = i * (width + gap);
      final track = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, width, size.height),
        radius,
      );
      canvas
        ..save()
        ..clipRRect(track)
        ..drawRRect(
          track,
          Paint()..color = AppColors.textTertiary.withValues(alpha: .3),
        );
      for (final (from, to, color) in parts) {
        final start = (from / perSegment - i).clamp(0.0, 1.0);
        final end = (to / perSegment - i).clamp(0.0, 1.0);
        if (end <= start) continue;
        canvas.drawRect(
          Rect.fromLTRB(
            left + width * start,
            0,
            left + width * end,
            size.height,
          ),
          Paint()..color = color,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SegmentsPainter oldDelegate) =>
      oldDelegate.essentialDone != essentialDone ||
      oldDelegate.flexibleDone != flexibleDone ||
      oldDelegate.total != total ||
      oldDelegate.direction != direction;
}
