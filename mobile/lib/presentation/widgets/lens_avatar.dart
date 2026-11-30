import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Lens, the AI guardian — a compact rounded robot with glowing
/// cyan eyes and violet/blue highlights. Friendly, not childish.
/// The painter is driven by [LensState] and an animation value
/// (0..1, repeating) so eyes blink, listening pulses, thinking
/// spins, and speaking shows a mouth waveform.
enum LensState {
  idle,
  listening,
  thinking,
  investigating,
  speaking,
  completed,
  error,
}

extension LensStateInfo on LensState {
  String get label {
    switch (this) {
      case LensState.idle:
        return 'Lens is ready';
      case LensState.listening:
        return 'Listening…';
      case LensState.thinking:
        return 'Thinking…';
      case LensState.investigating:
        return 'Investigating…';
      case LensState.speaking:
        return 'Speaking…';
      case LensState.completed:
        return 'Done';
      case LensState.error:
        return 'Something went wrong';
    }
  }
}

class LensAvatar extends StatefulWidget {
  const LensAvatar({super.key, this.size = 96, this.state = LensState.idle});

  final double size;
  final LensState state;

  @override
  State<LensAvatar> createState() => _LensAvatarState();
}

class _LensAvatarState extends State<LensAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final animation =
        reduceMotion ? const AlwaysStoppedAnimation<double>(0.25) : _controller;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: animation,
        builder:
            (context, _) => CustomPaint(
              painter: _LensPainter(
                state: widget.state,
                t: animation.value,
              ),
            ),
      ),
    );
  }
}

class _LensPainter extends CustomPainter {
  _LensPainter({required this.state, required this.t});

  final LensState state;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // Glow behind the robot.
    final glowPaint =
        Paint()
          ..color = AppTheme.electricCyan.withValues(alpha: 0.12 + 0.06 * math.sin(t * 2 * math.pi))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.drawCircle(Offset(cx, h * 0.52), w * 0.42, glowPaint);

    // Antenna with glowing tip.
    final antennaPaint =
        Paint()
          ..color = AppTheme.lavender
          ..strokeWidth = w * 0.03
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx, h * 0.16), Offset(cx, h * 0.06), antennaPaint);
    final tipPaint =
        Paint()
          ..color =
              state == LensState.listening
                  ? AppTheme.neonTurquoise
                  : AppTheme.violet
          ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, h * 0.05), w * 0.035, tipPaint);

    // Head: rounded dome.
    final headPaint =
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF22304D), Color(0xFF151E30)],
          ).createShader(Rect.fromLTWH(w * 0.14, h * 0.14, w * 0.72, h * 0.52))
          ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.16, w * 0.72, h * 0.46),
        Radius.circular(w * 0.16),
      ),
      headPaint,
    );
    final headBorder =
        Paint()
          ..color = AppTheme.electricCyan.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.015;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.16, w * 0.72, h * 0.46),
        Radius.circular(w * 0.16),
      ),
      headBorder,
    );

    // Eyes.
    final eyeY = h * 0.38;
    final eyeDx = w * 0.17;
    final blink = state == LensState.idle && (t % 1.0) > 0.92 ? 0.25 : 1.0;
    final eyeColor =
        state == LensState.error
            ? const Color(0xFFFBBF24)
            : state == LensState.completed
            ? AppTheme.riskLow
            : AppTheme.neonTurquoise;
    final eyePaint =
        Paint()
          ..color = eyeColor
          ..style = PaintingStyle.fill
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final pulse =
        state == LensState.listening
            ? 1.0 + 0.15 * math.sin(t * 4 * math.pi)
            : 1.0;
    for (final dx in <double>[-eyeDx, eyeDx]) {
      final r = w * 0.075 * pulse;
      if (state == LensState.completed) {
        // Happy arcs.
        final arcPaint =
            Paint()
              ..color = eyeColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * 0.03
              ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx + dx, eyeY), radius: r),
          math.pi * 1.15,
          math.pi * 0.7,
          false,
          arcPaint,
        );
      } else {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx + dx, eyeY),
            width: r * 2,
            height: r * 2 * blink,
          ),
          eyePaint,
        );
      }
    }

    // Thinking / investigating: small rotating arc above the head.
    if (state == LensState.thinking || state == LensState.investigating) {
      final arcPaint =
          Paint()
            ..color = AppTheme.violet
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.025
            ..strokeCap = StrokeCap.round;
      final start = t * 2 * math.pi;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, h * 0.10), radius: w * 0.06),
        start,
        math.pi * 1.2,
        false,
        arcPaint,
      );
    }

    // Investigating: scanning line across the face.
    if (state == LensState.investigating) {
      final y = h * (0.22 + 0.34 * ((t * 2) % 1.0));
      final scanPaint =
          Paint()
            ..color = AppTheme.neonTurquoise.withValues(alpha: 0.7)
            ..strokeWidth = w * 0.015;
      canvas.drawLine(
        Offset(w * 0.18, y),
        Offset(w * 0.82, y),
        scanPaint,
      );
    }

    // Mouth: speaking waveform, flat line otherwise.
    final mouthY = h * 0.55;
    final mouthPaint =
        Paint()
          ..color = AppTheme.lavender
          ..strokeWidth = w * 0.025
          ..strokeCap = StrokeCap.round;
    if (state == LensState.speaking) {
      for (var i = 0; i < 5; i++) {
        final x = cx + (i - 2) * w * 0.07;
        final amp = (0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * 6 * math.pi + i))).clamp(0.0, 1.0);
        final half = h * 0.035 * amp;
        canvas.drawLine(Offset(x, mouthY - half), Offset(x, mouthY + half), mouthPaint);
      }
    } else if (state == LensState.error) {
      canvas.drawLine(
        Offset(cx - w * 0.10, mouthY),
        Offset(cx + w * 0.10, mouthY),
        mouthPaint,
      );
    } else {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, mouthY - h * 0.02), radius: w * 0.08),
        math.pi * 0.15,
        math.pi * 0.7,
        false,
        mouthPaint,
      );
    }

    // Body: small rounded base with violet highlight.
    final bodyPaint =
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFF1B2740), Color(0xFF111827)],
          ).createShader(Rect.fromLTWH(w * 0.22, h * 0.64, w * 0.56, h * 0.26))
          ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.22, h * 0.64, w * 0.56, h * 0.26),
        Radius.circular(w * 0.10),
      ),
      bodyPaint,
    );
    final chestPaint =
        Paint()
          ..color = AppTheme.violet
          ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, h * 0.77), w * 0.035, chestPaint);
  }

  @override
  bool shouldRepaint(covariant _LensPainter oldDelegate) =>
      oldDelegate.state != state || oldDelegate.t != t;
}
