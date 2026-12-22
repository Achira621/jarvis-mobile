import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/jarvis_models.dart';

/// Futuristic animated HUD orb that reacts to Jarvis's current state.
class JarvisOrb extends StatefulWidget {
  final JarvisState state;
  final VoidCallback? onTap;

  const JarvisOrb({
    super.key,
    required this.state,
    this.onTap,
  });

  @override
  State<JarvisOrb> createState() => _JarvisOrbState();
}

class _JarvisOrbState extends State<JarvisOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color get _stateColor {
    switch (widget.state) {
      case JarvisState.idle:
        return const Color(0xFF00E5FF);
      case JarvisState.listening:
        return const Color(0xFF00FF9D);
      case JarvisState.thinking:
        return const Color(0xFFFFB300);
      case JarvisState.speaking:
        return const Color(0xFF40C4FF);
      case JarvisState.executing:
        return const Color(0xFFFF5252);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _stateColor;
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final pulse = widget.state == JarvisState.idle
              ? 1.0 + 0.03 * math.sin(_controller.value * 2 * math.pi)
              : 1.0 + 0.08 * math.sin(_controller.value * 6 * math.pi);

          return Transform.scale(
            scale: pulse,
            child: SizedBox(
              width: 148,
              height: 148,
              child: CustomPaint(
                painter: _OrbPainter(
                  progress: _controller.value,
                  color: color,
                  isActive: widget.state != JarvisState.idle,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        widget.state == JarvisState.listening
                            ? Icons.mic
                            : Icons.blur_on,
                        color: color,
                        size: 28,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.state.name.toUpperCase(),
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  final double progress;
  final Color color;
  final bool isActive;

  _OrbPainter({
    required this.progress,
    required this.color,
    required this.isActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Outer glow
    final glowPaint = Paint()
      ..color = color.withValues(alpha: isActive ? 0.25 : 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.drawCircle(center, radius * 0.72, glowPaint);

    // Rotating outer arc
    final outerPaint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    final startAngle = progress * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.88),
      startAngle,
      math.pi * 1.1,
      false,
      outerPaint,
    );

    // Counter-rotating inner arc
    final innerPaint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.68),
      -startAngle * 1.5,
      math.pi * 0.85,
      false,
      innerPaint,
    );

    // Core ring
    final corePaint = Paint()
      ..color = color.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius * 0.5, corePaint);
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.isActive != isActive;
}
