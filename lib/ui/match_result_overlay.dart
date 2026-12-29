import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class MatchResultOverlay extends StatefulWidget {
  const MatchResultOverlay({
    required this.title,
    required this.buttonLabel,
    required this.onPressed,
    this.subtitle,
    this.celebrate = true,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String buttonLabel;
  final VoidCallback onPressed;
  final bool celebrate;

  @override
  State<MatchResultOverlay> createState() => _MatchResultOverlayState();
}

class _MatchResultOverlayState extends State<MatchResultOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started &&
        widget.celebrate &&
        !MediaQuery.disableAnimationsOf(context)) {
      _started = true;
      _animation.forward();
    }
    if (MediaQuery.disableAnimationsOf(context)) _animation.stop();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xdd08191e),
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (widget.celebrate && !MediaQuery.disableAnimationsOf(context))
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _animation,
                builder: (context, _) => CustomPaint(
                  key: const ValueKey('win-fireworks'),
                  painter: _FireworksPainter(_animation.value),
                ),
              ),
            ),
          ),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.subtitle != null) ...[
                Text(
                  widget.subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xfff6c85f),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: widget.onPressed,
                child: Text(widget.buttonLabel),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const positions = [
      Offset(0.23, 0.25),
      Offset(0.76, 0.32),
      Offset(0.48, 0.15),
      Offset(0.25, 0.73),
      Offset(0.78, 0.70),
    ];
    const colors = [
      Color(0xffffcc5c),
      Color(0xff41dfd1),
      Color(0xffff7869),
      Color(0xfffff1ae),
      Color(0xff80b8ff),
    ];
    final length = math.min(size.width, size.height) * 0.22;
    for (var i = 0; i < positions.length; i++) {
      final local = (progress - i * 0.1) / 0.58;
      if (local <= 0 || local >= 1) continue;
      final expansion = 1 - math.pow(1 - local, 3).toDouble();
      final opacity = ((1 - local) * 255).round().clamp(0, 255);
      final center = Offset(
        positions[i].dx * size.width,
        positions[i].dy * size.height,
      );
      final paint = Paint()
        ..color = colors[i].withAlpha(opacity)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.5;
      for (var spark = 0; spark < 12; spark++) {
        final angle = spark * math.pi / 6 + i * 0.2;
        final direction = Offset(math.cos(angle), math.sin(angle));
        final fall = Offset(0, size.height * 0.025 * local * local);
        final end = center + direction * length * expansion + fall;
        final start = center + direction * length * expansion * 0.73 + fall;
        canvas.drawLine(start, end, paint);
        canvas.drawCircle(end, 2 * (1 - local) + 0.5, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FireworksPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
