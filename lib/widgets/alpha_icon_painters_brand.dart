import 'package:flutter/material.dart';

/// Paint context shared across all Alpha vector icon painters.
///
/// Built on the 24×24 grid (2px safe zone, 20×20 live area) with:
/// - Uniform rounded caps & joins (optical stroke bumped gently at <=16px)
/// - `wash`: subtle sculpted duotone tint inspired by dimensional-icons
/// - `thin`: quiet secondary inner detail stroke
class AlphaPainterCtx {
  final Canvas canvas;
  final Paint stroke;
  final Paint thin;
  final Paint fill;
  final Paint wash;
  final bool filled;

  const AlphaPainterCtx({
    required this.canvas,
    required this.stroke,
    required this.thin,
    required this.fill,
    required this.wash,
    required this.filled,
  });

  /// Draws a rounded shape with soft duotone fill first, then crisp outline.
  void drawSculptedPath(Path path, {bool skipWash = false}) {
    if (filled) {
      canvas.drawPath(path, fill);
    } else {
      if (!skipWash) canvas.drawPath(path, wash);
      canvas.drawPath(path, stroke);
    }
  }

  /// Draws a rounded rectangle with subtle sculpted depth wash + outline.
  void drawSculptedRRect(RRect rrect, {bool skipWash = false}) {
    if (filled) {
      canvas.drawRRect(rrect, fill);
    } else {
      if (!skipWash) canvas.drawRRect(rrect, wash);
      canvas.drawRRect(rrect, stroke);
    }
  }

  /// Draws a circle with subtle sculpted depth wash + outline.
  void drawSculptedCircle(Offset center, double radius, {bool skipWash = false}) {
    if (filled) {
      canvas.drawCircle(center, radius, fill);
    } else {
      if (!skipWash) canvas.drawCircle(center, radius, wash);
      canvas.drawCircle(center, radius, stroke);
    }
  }
}

/// Alpha's 13 original brand/signature glyphs — deliberately distinct from
/// ChatGPT/Gemini/Claude clichés while keeping instant visual clarity.
bool paintBrandGlyph(String name, AlphaPainterCtx p) {
  final c = p.canvas;
  final s = p.stroke;
  final t = p.thin;
  final f = p.fill;

  switch (name) {
    // Orbital prism compass — distinct from Gemini's plain 4-point star.
    case 'autoAi':
      final prism = Path()
        ..moveTo(11.6, 3.4)
        ..cubicTo(12.2, 7.6, 14.6, 10.0, 18.8, 10.6)
        ..cubicTo(14.6, 11.2, 12.2, 13.6, 11.6, 17.8)
        ..cubicTo(11.0, 13.6, 8.6, 11.2, 4.4, 10.6)
        ..cubicTo(8.6, 10.0, 11.0, 7.6, 11.6, 3.4)
        ..close();
      // Soft slanted orbital arc behind the prism.
      final orbit = Path()
        ..moveTo(4.6, 15.8)
        ..quadraticBezierTo(11.2, 21.8, 19.8, 14.6);
      c.drawPath(orbit, t);
      p.drawSculptedPath(prism);
      // Small orbiting satellite dot at upper right.
      c.drawCircle(const Offset(18.6, 5.2), 1.55, f);
      return true;

    // Compact chamfered AI monolith chip with sculpted inner α-arc cavity.
    case 'localAi':
      final body = RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.8, 4.8, 14.4, 14.4),
        const Radius.circular(4.4),
      );
      p.drawSculptedRRect(body);
      // Chunky short pins (3-side balance, 2 per side).
      for (final pos in [9.2, 14.8]) {
        c.drawLine(Offset(pos, 2.2), Offset(pos, 4.6), s);
        c.drawLine(Offset(pos, 19.4), Offset(pos, 21.8), s);
        c.drawLine(Offset(2.2, pos), Offset(4.6, pos), s);
        c.drawLine(Offset(19.4, pos), Offset(21.8, pos), s);
      }
      // Minimal Alpha loop inside with generous breathing room.
      c.drawCircle(const Offset(11.4, 12.2), 2.5, t);
      c.drawLine(const Offset(15.2, 9.2), const Offset(8.6, 15.0), s);
      return true;

    // Sculpted upward kinetic launch chevron + momentum dot (distinct from plain arrow).
    case 'send':
      final wing = Path()
        ..moveTo(6.2, 11.6)
        ..quadraticBezierTo(9.8, 8.6, 12.0, 5.0)
        ..quadraticBezierTo(14.2, 8.6, 17.8, 11.6);
      c.drawPath(wing, s);
      c.drawLine(const Offset(12.0, 5.8), const Offset(12.0, 15.6), s);
      // Grounded kinetic dot at base for balanced vertical mass.
      c.drawCircle(const Offset(12.0, 19.0), 1.45, f);
      return true;

    // Soft tactile rounded-bevel stop tile.
    case 'stop':
      final tile = RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.2, 6.2, 11.6, 11.6),
        const Radius.circular(3.8),
      );
      p.drawSculptedRRect(tile);
      return true;

    // Organic rounded river-fork with layered origin/destination nodes.
    case 'branch':
      c.drawLine(const Offset(6.8, 8.6), const Offset(6.8, 15.2), s);
      final fork = Path()
        ..moveTo(6.8, 14.6)
        ..cubicTo(6.8, 10.8, 17.2, 12.8, 17.2, 9.4);
      c.drawPath(fork, s);
      // Origin solid dot.
      c.drawCircle(const Offset(6.8, 17.6), 2.2, f);
      // Main line hollow node.
      p.drawSculptedCircle(const Offset(6.8, 6.4), 2.2);
      // Fork node with subtle wash.
      p.drawSculptedCircle(const Offset(17.2, 7.2), 2.3);
      return true;

    // Two overlapping offset comparison cards (feels physical, zero crossing lines).
    case 'abCompare':
      final backPeek = Path()
        ..moveTo(9.2, 7.2)
        ..lineTo(9.2, 6.2)
        ..arcToPoint(const Offset(11.8, 3.6), radius: const Radius.circular(2.6))
        ..lineTo(17.8, 3.6)
        ..arcToPoint(const Offset(20.4, 6.2), radius: const Radius.circular(2.6))
        ..lineTo(20.4, 14.0)
        ..arcToPoint(const Offset(17.8, 16.6), radius: const Radius.circular(2.6))
        ..lineTo(15.2, 16.6);
      c.drawPath(backPeek, t);
      final frontCard = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.6, 7.4, 11.4, 12.6),
        const Radius.circular(3.0),
      );
      p.drawSculptedRRect(frontCard);
      c.drawLine(const Offset(6.4, 12.0), const Offset(12.2, 12.0), t);
      c.drawLine(const Offset(6.4, 15.4), const Offset(10.4, 15.4), t);
      // Subtle peeking datum lines on rear card.
      c.drawLine(const Offset(16.6, 8.6), const Offset(18.0, 8.6), t);
      c.drawLine(const Offset(16.6, 11.8), const Offset(18.0, 11.8), t);
      return true;

    // Dual cushioned clamping plates squeezing toward a center datum bar.
    case 'compress':
      final bar = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.8, 11.0, 16.4, 2.0),
        const Radius.circular(1.0),
      );
      c.drawRRect(bar, p.wash);
      c.drawLine(const Offset(3.8, 12.0), const Offset(20.2, 12.0), s);
      final top = Path()
        ..moveTo(8.2, 4.4)
        ..quadraticBezierTo(12.0, 8.2, 15.8, 4.4);
      final bottom = Path()
        ..moveTo(8.2, 19.6)
        ..quadraticBezierTo(12.0, 15.8, 15.8, 19.6);
      c.drawPath(top, s);
      c.drawPath(bottom, s);
      c.drawCircle(const Offset(12.0, 7.9), 1.0, f);
      c.drawCircle(const Offset(12.0, 16.1), 1.0, f);
      return true;

    // Braun-inspired dual horizontal console faders with active tinted segments.
    case 'aiControls':
      // Top track + filled left rail.
      c.drawLine(const Offset(3.6, 8.2), const Offset(12.2, 8.2), s);
      c.drawLine(const Offset(17.8, 8.2), const Offset(20.4, 8.2), t);
      p.drawSculptedCircle(const Offset(15.0, 8.2), 2.7);
      // Bottom track + filled right rail.
      c.drawLine(const Offset(3.6, 15.8), const Offset(6.2, 15.8), t);
      c.drawLine(const Offset(11.8, 15.8), const Offset(20.4, 15.8), s);
      p.drawSculptedCircle(const Offset(9.0, 15.8), 2.7);
      return true;

    // Original layered rail-tab icon — distinct from ChatGPT's `[| ]` split square!
    case 'sidebarToggle':
      final spine = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 4.2, 5.8, 15.6),
        const Radius.circular(2.8),
      );
      p.drawSculptedRRect(spine);
      // Three soft peeking content bars on the right.
      c.drawLine(const Offset(12.6, 7.6), const Offset(20.4, 7.6), s);
      c.drawLine(const Offset(12.6, 12.0), const Offset(18.6, 12.0), s);
      c.drawLine(const Offset(12.6, 16.4), const Offset(16.6, 16.4), s);
      return true;

    // Original dialogue card + circular `+` compose seal (distinct from ChatGPT's square+pen!).
    case 'newChat':
      final card = Path()
        ..moveTo(12.8, 5.0)
        ..lineTo(7.4, 5.0)
        ..arcToPoint(const Offset(3.4, 9.0), radius: const Radius.circular(4.0), clockwise: false)
        ..lineTo(3.4, 15.2)
        ..arcToPoint(const Offset(7.4, 19.2), radius: const Radius.circular(4.0), clockwise: false)
        ..lineTo(10.0, 19.2)
        ..lineTo(13.6, 20.8)
        ..quadraticBezierTo(14.8, 21.3, 14.8, 20.0)
        ..lineTo(14.8, 19.2)
        ..lineTo(16.2, 19.2)
        ..arcToPoint(const Offset(20.2, 15.2), radius: const Radius.circular(4.0), clockwise: false)
        ..lineTo(20.2, 11.4);
      if (!p.filled) {
        c.drawPath(card, p.wash);
      }
      c.drawPath(card, s);
      // Subtle interior prompt line.
      c.drawLine(const Offset(7.4, 12.4), const Offset(12.8, 12.4), t);
      c.drawLine(const Offset(7.4, 15.4), const Offset(10.6, 15.4), t);
      // Crisp floating `+` compose seal top-right.
      c.drawLine(const Offset(18.0, 3.6), const Offset(18.0, 9.2), s);
      c.drawLine(const Offset(15.2, 6.4), const Offset(20.8, 6.4), s);
      return true;

    // Sculpted chunky vault key with pinhole & twin bevel teeth (Slot 1 / Free).
    case 'freeKey':
      p.drawSculptedCircle(const Offset(7.8, 14.4), 4.1);
      c.drawCircle(const Offset(7.0, 15.0), 1.0, f);
      c.drawLine(const Offset(11.1, 11.8), const Offset(19.8, 5.2), s);
      c.drawLine(const Offset(17.1, 7.2), const Offset(19.1, 9.7), s);
      c.drawLine(const Offset(14.6, 9.1), const Offset(16.2, 11.0), s);
      return true;

    // Sculpted rounded paid vault-note / card with center medallion.
    case 'paidKey':
      final note = RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.8, 5.8, 18.4, 12.4),
        const Radius.circular(3.8),
      );
      p.drawSculptedRRect(note);
      p.drawSculptedCircle(const Offset(12.0, 12.0), 2.8, skipWash: true);
      c.drawLine(const Offset(6.2, 10.6), const Offset(6.2, 13.4), t);
      c.drawLine(const Offset(17.8, 10.6), const Offset(17.8, 13.4), t);
      return true;

    // Soft chamfered intercom pillow bubble with gentle corner notch.
    case 'chatBubble':
      final bubble = Path()
        ..moveTo(8.2, 4.4)
        ..lineTo(15.8, 4.4)
        ..arcToPoint(const Offset(20.6, 9.2), radius: const Radius.circular(4.8))
        ..lineTo(20.6, 12.8)
        ..arcToPoint(const Offset(15.8, 17.6), radius: const Radius.circular(4.8))
        ..lineTo(10.0, 17.6)
        ..quadraticBezierTo(8.6, 17.6, 7.6, 18.5)
        ..lineTo(5.6, 20.1)
        ..cubicTo(4.7, 20.8, 3.8, 20.1, 4.1, 19.1)
        ..lineTo(4.8, 16.5)
        ..cubicTo(3.9, 15.5, 3.4, 14.2, 3.4, 12.8)
        ..lineTo(3.4, 9.2)
        ..arcToPoint(const Offset(8.2, 4.4), radius: const Radius.circular(4.8))
        ..close();
      p.drawSculptedPath(bubble);
      // Quiet inner dialogue rhythm lines.
      c.drawLine(const Offset(8.2, 9.8), const Offset(15.8, 9.8), t);
      c.drawLine(const Offset(8.2, 12.8), const Offset(13.2, 12.8), t);
      return true;

    default:
      return false;
  }
}
