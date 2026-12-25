import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Custom animated hourglass icon whose sand flows smoothly while [active] is
/// true and pauses cleanly when [active] is false.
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
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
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
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _HourglassPainter(
                progress: widget.active ? _controller.value : 0.0,
                active: widget.active,
                color: strokeColor,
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

    final framePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final sandPaint = Paint()
      ..color = active ? color : color.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;

    // Gentle flip during the final 10% of the cycle when active.
    final bool flipping = active && progress > 0.90;
    final double flipT = flipping ? (progress - 0.90) / 0.10 : 0.0;
    final double drainT = flipping ? 1.0 : (active ? progress / 0.90 : 0.25);

    canvas.save();
    if (flipping) {
      canvas.translate(cx, neckY);
      canvas.rotate(math.pi * Curves.easeInOut.transform(flipT));
      canvas.translate(-cx, -neckY);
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

    // Draw top sand draining downward.
    final topFraction = (1.0 - drainT).clamp(0.0, 1.0);
    if (topFraction > 0.02) {
      canvas.save();
      canvas.clipPath(topBulb);
      final topSandStartY = neckY - (neckY - topCapY) * topFraction * 0.84;
      canvas.drawRect(
        Rect.fromLTRB(0, topSandStartY, w, neckY),
        sandPaint,
      );
      canvas.restore();
    }

    // Draw falling stream & moving grains when active and not flipping.
    if (active && !flipping && topFraction > 0.02) {
      final streamPaint = Paint()
        ..color = color
        ..strokeWidth = math.max(1.0, w * 0.065)
        ..strokeCap = StrokeCap.round;
      final bottomFillTop =
          bottomCapY - (bottomCapY - neckY) * drainT * 0.78;
      canvas.drawLine(
        Offset(cx, neckY - strokeW * 0.2),
        Offset(cx, math.max(neckY + 1, bottomFillTop)),
        streamPaint,
      );

      // Subtle animated falling grain dot inside stream.
      final grainPhase = (progress * 5.0) % 1.0;
      final grainY = neckY + (bottomFillTop - neckY) * grainPhase;
      canvas.drawCircle(
        Offset(cx, grainY),
        math.max(0.9, w * 0.048),
        sandPaint,
      );
    }

    // Draw bottom sand piling upward.
    final bottomFraction = active ? drainT.clamp(0.0, 1.0) : 0.22;
    if (bottomFraction > 0.02) {
      canvas.save();
      canvas.clipPath(bottomBulb);
      final pileHeight = (bottomCapY - neckY) * bottomFraction * 0.78;
      final peakY = bottomCapY - pileHeight;
      final mound = Path()
        ..moveTo(0, bottomCapY)
        ..lineTo(0, peakY + pileHeight * 0.35)
        ..quadraticBezierTo(cx, peakY - pileHeight * 0.14, w, peakY + pileHeight * 0.35)
        ..lineTo(w, bottomCapY)
        ..close();
      canvas.drawPath(mound, sandPaint);
      canvas.restore();
    }

    // Draw glass bulbs outline.
    canvas.drawPath(topBulb, framePaint);
    canvas.drawPath(bottomBulb, framePaint);

    // Draw crisp top and bottom frame caps.
    final capPadding = w * 0.08;
    canvas.drawLine(
      Offset(cx - halfWidth - capPadding, topCapY),
      Offset(cx + halfWidth + capPadding, topCapY),
      framePaint,
    );
    canvas.drawLine(
      Offset(cx - halfWidth - capPadding, bottomCapY),
      Offset(cx + halfWidth + capPadding, bottomCapY),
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
