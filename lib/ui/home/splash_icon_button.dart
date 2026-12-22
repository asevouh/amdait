import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// An icon button that turns its icon inside a spreading splash.
class SplashIconButton extends StatefulWidget {
  const SplashIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.turns,
    this.isSelected,
    this.actAt = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  /// How far the icon turns. It should look the same afterwards.
  final double turns;
  final bool? isSelected;

  /// Share of the animation shown before [onPressed] runs, for actions that
  /// cover the button.
  final double actAt;

  @override
  State<SplashIconButton> createState() => _SplashIconButtonState();
}

class _SplashIconButtonState extends State<SplashIconButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 440),
  )..addListener(_actWhenDue);
  late final Animation<double> _turn = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  bool _pending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _press() {
    if (_pending) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onPressed();
      return;
    }
    _pending = widget.actAt > 0;
    _controller.forward(from: 0);
    if (!_pending) widget.onPressed();
  }

  void _actWhenDue() {
    if (!_pending || _controller.value < widget.actAt) return;
    _pending = false;
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SplashPainter(_controller, Theme.of(context).colorScheme.primary),
    child: IconButton(
      onPressed: _press,
      tooltip: widget.tooltip,
      isSelected: widget.isSelected,
      icon: RotationTransition(
        turns: Tween<double>(begin: 0, end: widget.turns).animate(_turn),
        child: Icon(widget.icon),
      ),
    ),
  );
}

/// A filled circle that spreads and fades, led by a thin ring.
class _SplashPainter extends CustomPainter {
  const _SplashPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t == 0 || t == 1) return;
    final center = size.center(Offset.zero);
    final spread = Curves.easeOutCubic.transform(t);
    canvas
      ..drawCircle(
        center,
        AppSpacing.touch * .6 * spread,
        Paint()..color = color.withValues(alpha: .4 * (1 - t)),
      )
      ..drawCircle(
        center,
        AppSpacing.touch * .85 * spread,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - t)
          ..color = color.withValues(alpha: .8 * (1 - t)),
      );
  }

  @override
  bool shouldRepaint(_SplashPainter oldDelegate) => oldDelegate.color != color;
}
