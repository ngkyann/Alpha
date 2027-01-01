import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Custom animated hourglass icon with:
/// - Funneling two-tone golden sand in the upper bulb
/// - Continuous shimmering stream with 3 staggered falling grains & landing spark
/// - Conical rising sand mound in the lower bulb
/// - Glass specular glint & soft pulsing amber halo when [active] is true
/// - Weighted spring flip on cycle reset AND instant flip-pop when activated
class AnimatedHourglassIcon extends StatefulWidget {
  final bool active;
  final double size;
  final Color? color;
  final Color? activeColor;

  const AnimatedHourglassIcon({
    super.key,
    required this.active,
    this.size = 20,
    this.color,
    this.activeColor,
  });

  static const Color defaultActiveAmber = Color(0xFFD97706);

  @override
  State<AnimatedHourglassIcon> createState() => _AnimatedHourglassIconState();
}

class _AnimatedHourglassIconState extends State<AnimatedHourglassIcon>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _toggleController;

  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _toggleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncController();
  }

  @override
  void didUpdateWidget(covariant AnimatedHourglassIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    _syncController();
    if (!_disableAnimations) {
      _toggleController.forward(from: 0.0);
    }
  }

  void _syncController() {
    if (widget.active && !_disableAnimations) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller
        ..stop()
        ..value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _toggleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strokeColor = widget.active
        ? (widget.activeColor ?? AnimatedHourglassIcon.defaultActiveAmber)
        : (widget.color ?? colors.onSurfaceVariant);

    return Semantics(
      label: widget.active
          ? 'Temporary chat active hourglass'
          : 'Temporary chat inactive hourglass',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: Listenable.merge([_controller, _toggleController]),
          builder: (context, _) {
            final toggleT = _toggleController.value;
            final togglePop = _toggleController.isAnimating
                ? (1.0 + math.sin(toggleT * math.pi) * 0.22)
                : 1.0;
            final toggleSpin = _toggleController.isAnimating && widget.active
                ? Curves.easeOutBack.transform(toggleT) * math.pi
                : 0.0;
            return Transform.scale(
              scale: togglePop,
              child: Transform.rotate(
                angle: toggleSpin,
                child: CustomPaint(
                  painter: _HourglassPainter(
                    progress: widget.active ? _controller.value : 0.0,
                    active: widget.active,
                    color: strokeColor,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HourglassPainter extends CustomPainter {
  final double progress;
  final bool active;
  final Color color;

  const _HourglassPainter({
    required this.progress,
    required this.active,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final strokeW = math.max(1.3, w * 0.075);

    final topCapY = h * 0.12;
    final bottomCapY = h * 0.88;
    final neckY = h * 0.50;
    final halfWidth = w * 0.31;
    final neckHalf = w * 0.055;

    final warmSandLight = Color.lerp(color, const Color(0xFFFDE68A), 0.52)!;
    final warmSandDeep = Color.lerp(color, const Color(0xFF92400E), 0.22)!;

    // Soft pulsing ambient glow behind active hourglass.
    if (active) {
      final breath = 0.5 - 0.5 * math.cos(progress * math.pi * 2);
      canvas.drawCircle(
        Offset(cx, neckY),
        w * (0.44 + 0.08 * breath),
        Paint()
          ..color = color.withValues(alpha: 0.10 + 0.12 * breath)
          ..style = PaintingStyle.fill,
      );
    }

    final framePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final glassFillPaint = Paint()
      ..color = active
          ? color.withValues(alpha: 0.10)
          : color.withValues(alpha: 0.04)
      ..style = PaintingStyle.fill;

    // Weighted flip during final 16% of the cycle when active.
    final bool flipping = active && progress > 0.84;
    final double flipT = flipping ? (progress - 0.84) / 0.16 : 0.0;
    final double drainT = flipping ? 1.0 : (active ? progress / 0.84 : 0.28);

    canvas.save();
    if (flipping) {
      final eased = Curves.easeInOutBack.transform(flipT.clamp(0.0, 1.0));
      canvas.translate(cx, neckY);
      canvas.rotate(math.pi * eased);
      canvas.translate(-cx, -neckY);

      // Subtle shimmer ring during flip reset.
      final ringAlpha = math.sin(flipT * math.pi) * 0.42;
      if (ringAlpha > 0.02) {
        canvas.drawCircle(
          Offset.zero,
          w * (0.40 + flipT * 0.18),
          Paint()
            ..color = warmSandLight.withValues(alpha: ringAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
      }
    }

    // Build inner glass clip paths for upper and lower bulbs.
    final topBulb = Path()
      ..moveTo(cx - halfWidth, topCapY + strokeW * 0.5)
      ..lineTo(cx + halfWidth, topCapY + strokeW * 0.5)
      ..quadraticBezierTo(
        cx + halfWidth * 0.92,
        neckY - h * 0.11,
        cx + neckHalf,
        neckY,
      )
      ..lineTo(cx - neckHalf, neckY)
      ..quadraticBezierTo(
        cx - halfWidth * 0.92,
        neckY - h * 0.11,
        cx - halfWidth,
        topCapY + strokeW * 0.5,
      )
      ..close();

    final bottomBulb = Path()
      ..moveTo(cx - neckHalf, neckY)
      ..lineTo(cx + neckHalf, neckY)
      ..quadraticBezierTo(
        cx + halfWidth * 0.92,
        neckY + h * 0.11,
        cx + halfWidth,
        bottomCapY - strokeW * 0.5,
      )
      ..lineTo(cx - halfWidth, bottomCapY - strokeW * 0.5)
      ..quadraticBezierTo(
        cx - halfWidth * 0.92,
        neckY + h * 0.11,
        cx - neckHalf,
        neckY,
      )
      ..close();

    // Subtle glass tint inside both bulbs.
    canvas.drawPath(topBulb, glassFillPaint);
    canvas.drawPath(bottomBulb, glassFillPaint);

    final sandShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: active
          ? [warmSandLight, color, warmSandDeep]
          : [color.withValues(alpha: 0.48), color.withValues(alpha: 0.32)],
    ).createShader(Rect.fromLTWH(0, topCapY, w, bottomCapY - topCapY));

    final sandPaint = Paint()
      ..shader = sandShader
      ..style = PaintingStyle.fill;

    // Upper sand with realistic concave funnel dip at center.
    final topFraction = (1.0 - drainT).clamp(0.0, 1.0);
    if (topFraction > 0.02) {
      canvas.save();
      canvas.clipPath(topBulb);
      final topSandStartY = neckY - (neckY - topCapY) * topFraction * 0.85;
      final dip = active ? (h * 0.055 * (1.0 - topFraction * 0.45)) : 0.0;
      final upperPath = Path()
        ..moveTo(0, topSandStartY)
        ..quadraticBezierTo(cx, topSandStartY + dip, w, topSandStartY)
        ..lineTo(w, neckY)
        ..lineTo(0, neckY)
        ..close();
      canvas.drawPath(upperPath, sandPaint);
      canvas.restore();
    }

    // Falling shimmering stream + 3 staggered grains + tiny landing splash.
    final bottomFillTop =
        bottomCapY - (bottomCapY - neckY) * drainT * 0.78;
    if (active && !flipping && topFraction > 0.02) {
      canvas.drawLine(
        Offset(cx, neckY - strokeW * 0.15),
        Offset(cx, math.max(neckY + 1, bottomFillTop)),
        Paint()
          ..color = warmSandLight.withValues(alpha: 0.88)
          ..strokeWidth = math.max(0.95, w * 0.052)
          ..strokeCap = StrokeCap.round,
      );

      final fallHeight = math.max(1.0, bottomFillTop - neckY);
      for (var i = 0; i < 3; i++) {
        final phase = ((progress * 4.5) + i / 3.0) % 1.0;
        final gx = cx + math.sin((phase + i) * math.pi * 2) * (w * 0.015);
        final gy = neckY + fallHeight * phase;
        canvas.drawCircle(
          Offset(gx, gy),
          math.max(0.75, w * (0.036 + 0.015 * (1.0 - phase))),
          Paint()
            ..color = Color.lerp(warmSandLight, color, phase)!
            ..style = PaintingStyle.fill,
        );
      }

      // Tiny spark where stream hits top of lower sand mound.
      final sparkPulse = 0.5 + 0.5 * math.sin(progress * math.pi * 16);
      canvas.drawCircle(
        Offset(cx, bottomFillTop),
        math.max(1.0, w * (0.055 + 0.03 * sparkPulse)),
        Paint()
          ..color = warmSandLight.withValues(alpha: 0.45 + 0.35 * sparkPulse)
          ..style = PaintingStyle.fill,
      );
    }

    // Lower sand piling upward into a soft conical mound.
    final bottomFraction = active ? drainT.clamp(0.0, 1.0) : 0.24;
    if (bottomFraction > 0.02) {
      canvas.save();
      canvas.clipPath(bottomBulb);
      final pileHeight = (bottomCapY - neckY) * bottomFraction * 0.78;
      final peakY = bottomCapY - pileHeight;
      final mound = Path()
        ..moveTo(0, bottomCapY)
        ..lineTo(0, peakY + pileHeight * 0.40)
        ..quadraticBezierTo(
          cx,
          peakY - pileHeight * 0.16,
          w,
          peakY + pileHeight * 0.40,
        )
        ..lineTo(w, bottomCapY)
        ..close();
      canvas.drawPath(mound, sandPaint);
      canvas.restore();
    }

    // Crisp specular glass glint sweep along left edge.
    final glintPaint = Paint()
      ..color = Colors.white.withValues(alpha: active ? 0.38 : 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.75, w * 0.045)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx - halfWidth * 0.58, topCapY + h * 0.12),
      Offset(cx - halfWidth * 0.36, neckY - h * 0.14),
      glintPaint,
    );
    canvas.drawLine(
      Offset(cx - halfWidth * 0.42, neckY + h * 0.18),
      Offset(cx - halfWidth * 0.62, bottomCapY - h * 0.12),
      glintPaint,
    );

    // Glass bulbs outline.
    canvas.drawPath(topBulb, framePaint);
    canvas.drawPath(bottomBulb, framePaint);

    // Crisp top and bottom caps with tiny finial dots on corners.
    final capPadding = w * 0.08;
    final leftCapX = cx - halfWidth - capPadding;
    final rightCapX = cx + halfWidth + capPadding;
    canvas.drawLine(Offset(leftCapX, topCapY), Offset(rightCapX, topCapY), framePaint);
    canvas.drawLine(
      Offset(leftCapX, bottomCapY),
      Offset(rightCapX, bottomCapY),
      framePaint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HourglassPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.active != active ||
        oldDelegate.color != color;
  }
}
