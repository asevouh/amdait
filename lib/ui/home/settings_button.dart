import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../common/formatting.dart';

/// The gear of the main screen. It turns inside a spreading splash, and the
/// settings open while that is still running so that nothing feels delayed.
class SettingsButton extends StatefulWidget {
  const SettingsButton({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  State<SettingsButton> createState() => _SettingsButtonState();
}

class _SettingsButtonState extends State<SettingsButton>
    with SingleTickerProviderStateMixin {
  /// Share of the animation that is seen before the settings open.
  static const double _openAt = .5;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 440),
  )..addListener(_openWhenDue);
  late final Animation<double> _turn = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  bool _opening = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _press() {
    if (_opening) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onOpen();
      return;
    }
    _opening = true;
    _controller.forward(from: 0);
  }

  void _openWhenDue() {
    if (!_opening || _controller.value < _openAt) return;
    _opening = false;
    widget.onOpen();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SplashPainter(_controller, Theme.of(context).colorScheme.primary),
    child: IconButton(
      onPressed: _press,
      tooltip: context.l10n.settings,
      icon: RotationTransition(
        // A third of a turn; the gear looks the same at rest again.
        turns: Tween<double>(begin: 0, end: 1 / 3).animate(_turn),
        child: const Icon(Icons.settings_rounded),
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
