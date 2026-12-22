import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/task.dart';
import '../../theme/app_theme.dart';

/// Outline of a [MarkControl]. Each kind of task has its own, so the nature of
/// the commitment is readable without colour or extra labels.
enum MarkShape {
  /// Essential: a firm ring.
  ring,

  /// Flexible: an open, dashed ring.
  dashedRing,

  /// One-time task: a box to tick off.
  box,

  /// Goal: a plus that turns into a tick once practiced today.
  plus;

  static MarkShape of(TaskKind kind) => switch (kind) {
    TaskKind.essential => ring,
    TaskKind.flexible => dashedRing,
    TaskKind.oneTime => box,
    TaskKind.goal => plus,
  };
}

/// The app's check button. Completion is drawn as one stroke of a pen, like
/// signing off the task.
class MarkControl extends StatefulWidget {
  const MarkControl({
    super.key,
    required this.done,
    required this.shape,
    required this.semanticLabel,
    required this.onChanged,
    this.size = 24,
  });

  final bool done;
  final MarkShape shape;
  final String semanticLabel;
  final ValueChanged<bool>? onChanged;
  final double size;

  @override
  State<MarkControl> createState() => _MarkControlState();
}

class _MarkControlState extends State<MarkControl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDurations.medium,
    reverseDuration: AppDurations.quick,
    value: widget.done ? 1 : 0,
  );

  @override
  void didUpdateWidget(MarkControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.done == widget.done) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.done ? 1 : 0;
    } else {
      widget.done ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.lightImpact();
    widget.onChanged!(!widget.done);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    return Semantics(
      label: widget.semanticLabel,
      checked: widget.done,
      button: true,
      enabled: enabled,
      excludeSemantics: true,
      onTap: enabled ? _toggle : null,
      child: InkResponse(
        onTap: enabled ? _toggle : null,
        radius: AppSpacing.touch / 2,
        child: SizedBox.square(
          dimension: AppSpacing.touch,
          child: Center(
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _MarkPainter(
                _controller,
                widget.shape,
                Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.progress, this.shape, this.color)
    : super(repaint: progress);

  final Animation<double> progress;
  final MarkShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOut.transform(progress.value);
    final rect = Offset.zero & size;
    final outline = Path();
    if (shape == MarkShape.box) {
      outline.addRRect(
        RRect.fromRectAndRadius(
          rect.deflate(1),
          Radius.circular(size.width * .3),
        ),
      );
    } else {
      outline.addOval(rect.deflate(1));
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = color;

    if (t < 1) {
      switch (shape) {
        case MarkShape.dashedRing:
          _paintDashes(canvas, rect.deflate(1), stroke);
        case MarkShape.plus:
          _paintPlus(canvas, size, stroke, 1 - t);
        case MarkShape.ring:
        case MarkShape.box:
          canvas.drawPath(outline, stroke);
      }
    }
    if (t > 0) {
      canvas.drawPath(outline, Paint()..color = color.withValues(alpha: t));
      _paintTick(canvas, size, t);
    }
  }

  void _paintDashes(Canvas canvas, Rect rect, Paint paint) {
    const count = 9;
    const step = 2 * math.pi / count;
    for (var i = 0; i < count; i++) {
      canvas.drawArc(rect, i * step, step * .5, false, paint);
    }
  }

  void _paintPlus(Canvas canvas, Size size, Paint paint, double scale) {
    canvas.drawOval(
      (Offset.zero & size).deflate(1),
      Paint()..color = color.withValues(alpha: .18),
    );
    final center = size.center(Offset.zero);
    final arm = size.width * .22 * scale;
    paint.color = color;
    canvas
      ..drawLine(center.translate(-arm, 0), center.translate(arm, 0), paint)
      ..drawLine(center.translate(0, -arm), center.translate(0, arm), paint);
  }

  /// A tick whose long side curves like handwriting.
  void _paintTick(Canvas canvas, Size size, double t) {
    final w = size.width;
    final tick = Path()
      ..moveTo(w * .28, w * .53)
      ..quadraticBezierTo(w * .37, w * .58, w * .43, w * .69)
      ..quadraticBezierTo(w * .53, w * .44, w * .74, w * .32);
    final metric = tick.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.onAccent,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}
