import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../common/formatting.dart';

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
                  style: text.titleSmall?.copyWith(color: AppColors.accent),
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
          if (quote != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                quote!,
                style: text.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          if (board.dailyTotal > 0)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _DayProgress(
                done: board.dailyDone,
                total: board.dailyTotal,
              ),
            ),
        ],
      ),
    );
  }
}

class _DayProgress extends StatelessWidget {
  const _DayProgress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final complete = done == total;
    return Semantics(
      label: l10n.dailyProgressLabel(done, total),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: done.toDouble()),
            duration: AppDurations.medium,
            curve: Curves.easeOut,
            builder: (context, value, _) => CustomPaint(
              size: const Size(double.infinity, 6),
              painter: _SegmentsPainter(
                done: value,
                total: total,
                direction: Directionality.of(context),
              ),
            ),
          ),
          Text(
            complete ? l10n.dailyAllDone : l10n.dailyProgress(done, total),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: complete ? AppColors.accent : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// One segment per daily task, filled from the reading start.
class _SegmentsPainter extends CustomPainter {
  const _SegmentsPainter({
    required this.done,
    required this.total,
    required this.direction,
  });

  final double done;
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
    final segments = total <= 20 ? total : 1;
    final gap = segments == 1 ? 0.0 : 4.0;
    final width = (size.width - gap * (segments - 1)) / segments;
    final filled = done / total * segments;
    final radius = Radius.circular(size.height / 2);
    for (var i = 0; i < segments; i++) {
      final left = i * (width + gap);
      final rect = Rect.fromLTWH(left, 0, width, size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, radius),
        Paint()..color = AppColors.surfaceRaised,
      );
      final fraction = (filled - i).clamp(0.0, 1.0);
      if (fraction > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, 0, width * fraction, size.height),
            radius,
          ),
          Paint()..color = AppColors.accent,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SegmentsPainter old) =>
      old.done != done || old.total != total || old.direction != direction;
}
