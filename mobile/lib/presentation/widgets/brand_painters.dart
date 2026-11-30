import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The PrivacyLens AI logo as a vector painter — the same mark as
/// `assets/brand/logo.png` (shield + camera aperture + padlock,
/// cyan → violet gradient), drawn in Flutter so it stays crisp at
/// any size and works in the header, the assistant identity, the
/// About screen, and the splash transition.
class LogoPainter extends CustomPainter {
  const LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final gradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: const <Color>[
        AppTheme.electricCyan,
        AppTheme.neonTurquoise,
        AppTheme.violet,
      ],
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    final paint =
        Paint()
          ..shader = gradient
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2.5, w * 0.022)
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round;

    // Shield outline.
    final cx = w / 2;
    final shield = Path()
      ..moveTo(cx - w * 0.30, h * 0.19)
      ..lineTo(cx - w * 0.09, h * 0.15)
      ..lineTo(cx + w * 0.09, h * 0.15)
      ..lineTo(cx + w * 0.30, h * 0.19)
      ..lineTo(cx + w * 0.30, h * 0.43)
      ..lineTo(cx + w * 0.19, h * 0.66)
      ..lineTo(cx, h * 0.83)
      ..lineTo(cx - w * 0.19, h * 0.66)
      ..lineTo(cx - w * 0.30, h * 0.43)
      ..close();
    canvas.drawPath(shield, paint);

    // Aperture: outer ring + six blades + inner lens.
    final ax = cx;
    final ay = h * 0.46;
    final r = w * 0.21;
    canvas.drawCircle(Offset(ax, ay), r, paint);
    for (var k = 0; k < 6; k++) {
      final a1 = (60 * k + 30) * math.pi / 180;
      final a2 = (60 * k + 90) * math.pi / 180;
      canvas.drawLine(
        Offset(ax + r * 0.97 * math.cos(a1), ay + r * 0.97 * math.sin(a1)),
        Offset(ax + r * 0.55 * math.cos(a2), ay + r * 0.55 * math.sin(a2)),
        paint,
      );
    }
    canvas.drawCircle(Offset(ax, ay), r * 0.42, paint);

    // Padlock at the shield base.
    final pw = w * 0.15;
    final ph = h * 0.10;
    final px = cx - pw / 2;
    final py = h * 0.74;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, py), radius: w * 0.055),
      math.pi,
      math.pi,
      false,
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(px, py, pw, ph),
        Radius.circular(w * 0.02),
      ),
      paint,
    );
    final dotPaint =
        Paint()
          ..shader = gradient
          ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, py + ph * 0.45), w * 0.012, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LogoWidget extends StatelessWidget {
  const LogoWidget({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: const LogoPainter()),
    );
  }
}

/// Animated shield hero for the Home command center: a pulsing
/// glow ring, the shield + aperture mark, and a slowly rotating
/// aperture. Respects reduced motion — when
/// [MediaQuery.disableAnimations] is on, the hero is static.
class ShieldHero extends StatefulWidget {
  const ShieldHero({super.key, this.size = 180, this.monitoringOn = true});

  final double size;
  final bool monitoringOn;

  @override
  State<ShieldHero> createState() => _ShieldHeroState();
}

class _ShieldHeroState extends State<ShieldHero>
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

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final animation =
        reduceMotion
            ? const AlwaysStoppedAnimation<double>(0)
            : _controller;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final t = animation.value;
          return CustomPaint(
            painter: _ShieldHeroPainter(
              pulse: reduceMotion ? 0.5 : (0.5 + 0.5 * math.sin(t * 2 * math.pi)),
              rotation: reduceMotion ? 0 : t * 2 * math.pi,
              monitoringOn: widget.monitoringOn,
            ),
            child: Center(
              child: LogoWidget(size: widget.size * 0.62),
            ),
          );
        },
      ),
    );
  }
}

class _ShieldHeroPainter extends CustomPainter {
  _ShieldHeroPainter({
    required this.pulse,
    required this.rotation,
    required this.monitoringOn,
  });

  final double pulse;
  final double rotation;
  final bool monitoringOn;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final base = size.width / 2;
    // Pulsing glow rings.
    for (var i = 0; i < 2; i++) {
      final phase = (pulse + i * 0.5) % 1.0;
      final ringPaint =
          Paint()
            ..color = (monitoringOn
                    ? AppTheme.neonTurquoise
                    : AppTheme.textSecondary)
                .withValues(alpha: (1 - phase) * 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2;
      canvas.drawCircle(center, base * (0.55 + phase * 0.45), ringPaint);
    }
    // Rotating dashed aperture ring around the logo.
    final dashPaint =
        Paint()
          ..color = AppTheme.electricCyan.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
    final radius = base * 0.98;
    for (var k = 0; k < 12; k++) {
      final a = rotation + k * math.pi / 6;
      final a2 = a + math.pi / 18;
      canvas.drawLine(
        Offset(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a)),
        Offset(center.dx + radius * math.cos(a2), center.dy + radius * math.sin(a2)),
        dashPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ShieldHeroPainter oldDelegate) =>
      oldDelegate.pulse != pulse || oldDelegate.rotation != rotation;
}
