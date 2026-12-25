import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'alpha_icon_painters_brand.dart';

/// Navigation, chrome, and core action glyphs drawn on Alpha's 24×24 sculpted
/// rounded grid.
bool paintUiGlyph(String name, AlphaPainterCtx p) {
  final c = p.canvas;
  final s = p.stroke;
  final t = p.thin;
  final f = p.fill;

  switch (name) {
    case 'back':
      c.drawLine(const Offset(19.2, 12.0), const Offset(5.2, 12.0), s);
      c.drawPath(
        Path()
          ..moveTo(10.8, 6.2)
          ..quadraticBezierTo(7.8, 9.8, 4.8, 12.0)
          ..quadraticBezierTo(7.8, 14.2, 10.8, 17.8),
        s,
      );
      return true;

    case 'arrowDown':
      c.drawLine(const Offset(12.0, 4.6), const Offset(12.0, 18.8), s);
      c.drawPath(
        Path()
          ..moveTo(6.4, 13.4)
          ..quadraticBezierTo(9.8, 16.4, 12.0, 19.2)
          ..quadraticBezierTo(14.2, 16.4, 17.6, 13.4),
        s,
      );
      return true;

    case 'arrowUp':
      c.drawLine(const Offset(12.0, 19.4), const Offset(12.0, 5.2), s);
      c.drawPath(
        Path()
          ..moveTo(6.4, 10.6)
          ..quadraticBezierTo(9.8, 7.6, 12.0, 4.8)
          ..quadraticBezierTo(14.2, 7.6, 17.6, 10.6),
        s,
      );
      return true;

    case 'chevronLeft':
      c.drawPath(
        Path()
          ..moveTo(14.8, 6.0)
          ..quadraticBezierTo(11.6, 9.6, 8.8, 12.0)
          ..quadraticBezierTo(11.6, 14.4, 14.8, 18.0),
        s,
      );
      return true;

    case 'chevronRight':
      c.drawPath(
        Path()
          ..moveTo(9.2, 6.0)
          ..quadraticBezierTo(12.4, 9.6, 15.2, 12.0)
          ..quadraticBezierTo(12.4, 14.4, 9.2, 18.0),
        s,
      );
      return true;

    case 'chevronDown':
    case 'expandMore':
      c.drawPath(
        Path()
          ..moveTo(6.2, 9.2)
          ..quadraticBezierTo(9.6, 12.4, 12.0, 15.0)
          ..quadraticBezierTo(14.4, 12.4, 17.8, 9.2),
        s,
      );
      return true;

    case 'chevronUp':
      c.drawPath(
        Path()
          ..moveTo(6.2, 14.8)
          ..quadraticBezierTo(9.6, 11.6, 12.0, 9.0)
          ..quadraticBezierTo(14.4, 11.6, 17.8, 14.8),
        s,
      );
      return true;

    // 3 staggered friendly rounded bars (full / 74% / 52%).
    case 'menu':
      c.drawLine(const Offset(4.2, 7.0), const Offset(19.8, 7.0), s);
      c.drawLine(const Offset(4.2, 12.0), const Offset(16.0, 12.0), s);
      c.drawLine(const Offset(4.2, 17.0), const Offset(12.6, 17.0), s);
      return true;

    case 'menuOpen':
      c.drawLine(const Offset(4.2, 7.0), const Offset(12.8, 7.0), s);
      c.drawLine(const Offset(4.2, 12.0), const Offset(10.8, 12.0), s);
      c.drawLine(const Offset(4.2, 17.0), const Offset(12.8, 17.0), s);
      c.drawPath(
        Path()
          ..moveTo(19.4, 8.6)
          ..lineTo(15.6, 12.0)
          ..lineTo(19.4, 15.4),
        s,
      );
      return true;

    case 'close':
      c.drawLine(const Offset(6.4, 6.4), const Offset(17.6, 17.6), s);
      c.drawLine(const Offset(17.6, 6.4), const Offset(6.4, 17.6), s);
      return true;

    // 3 soft balanced dots with subtle center prominence.
    case 'more':
      c.drawCircle(const Offset(5.6, 12.0), 1.65, f);
      c.drawCircle(const Offset(12.0, 12.0), 1.85, f);
      c.drawCircle(const Offset(18.4, 12.0), 1.65, f);
      return true;

    case 'openInNew':
      final box = Path()
        ..moveTo(11.4, 5.4)
        ..lineTo(7.4, 5.4)
        ..arcToPoint(const Offset(4.2, 8.6), radius: const Radius.circular(3.2), clockwise: false)
        ..lineTo(4.2, 16.6)
        ..arcToPoint(const Offset(7.4, 19.8), radius: const Radius.circular(3.2), clockwise: false)
        ..lineTo(15.4, 19.8)
        ..arcToPoint(const Offset(18.6, 16.6), radius: const Radius.circular(3.2), clockwise: false)
        ..lineTo(18.6, 12.6);
      c.drawPath(box, s);
      c.drawLine(const Offset(11.8, 12.2), const Offset(19.4, 4.6), s);
      c.drawPath(
        Path()
          ..moveTo(14.6, 4.4)
          ..lineTo(19.6, 4.4)
          ..lineTo(19.6, 9.4),
        s,
      );
      return true;

    case 'expand':
      c.drawPath(
        Path()
          ..moveTo(14.6, 4.6)
          ..lineTo(19.4, 4.6)
          ..lineTo(19.4, 9.4),
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(9.4, 19.4)
          ..lineTo(4.6, 19.4)
          ..lineTo(4.6, 14.6),
        s,
      );
      c.drawLine(const Offset(19.2, 4.8), const Offset(13.8, 10.2), s);
      c.drawLine(const Offset(4.8, 19.2), const Offset(10.2, 13.8), s);
      return true;

    // Braun/Dieter Rams inspired smooth 6-lobe precision dial (no jagged gear!).
    case 'settings':
      final knob = Path();
      const lobes = 6;
      const steps = 60;
      for (var i = 0; i <= steps; i++) {
        final a = (i / steps) * math.pi * 2;
        final r = 7.7 + 1.35 * math.cos(a * lobes);
        final x = 12.0 + r * math.cos(a);
        final y = 12.0 + r * math.sin(a);
        if (i == 0) {
          knob.moveTo(x, y);
        } else {
          knob.lineTo(x, y);
        }
      }
      knob.close();
      p.drawSculptedPath(knob);
      c.drawCircle(const Offset(12.0, 12.0), 3.0, s);
      c.drawCircle(const Offset(12.0, 12.0), 1.0, f);
      return true;

    case 'add':
      c.drawLine(const Offset(12.0, 5.2), const Offset(12.0, 18.8), s);
      c.drawLine(const Offset(5.2, 12.0), const Offset(18.8, 12.0), s);
      return true;

    case 'addCircle':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.6);
      c.drawLine(const Offset(12.0, 8.2), const Offset(12.0, 15.8), s);
      c.drawLine(const Offset(8.2, 12.0), const Offset(15.8, 12.0), s);
      return true;

    case 'edit':
      final body = Path()
        ..moveTo(15.4, 4.4)
        ..cubicTo(16.4, 3.4, 18.0, 3.4, 19.0, 4.4)
        ..lineTo(19.6, 5.0)
        ..cubicTo(20.6, 6.0, 20.6, 7.6, 19.6, 8.6)
        ..lineTo(9.4, 18.8)
        ..lineTo(4.4, 19.6)
        ..lineTo(5.2, 14.6)
        ..close();
      p.drawSculptedPath(body);
      c.drawLine(const Offset(13.6, 6.4), const Offset(17.6, 10.4), t);
      return true;

    case 'copy':
      final back = Path()
        ..moveTo(15.8, 6.8)
        ..lineTo(15.8, 5.4)
        ..arcToPoint(const Offset(13.2, 2.8), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(6.0, 2.8)
        ..arcToPoint(const Offset(3.4, 5.4), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(3.4, 14.2)
        ..arcToPoint(const Offset(6.0, 16.8), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(7.4, 16.8);
      c.drawPath(back, t);
      final front = RRect.fromRectAndRadius(
        const Rect.fromLTWH(8.4, 7.6, 12.0, 13.2),
        const Radius.circular(3.0),
      );
      p.drawSculptedRRect(front);
      return true;

    case 'delete':
      final lid = Path()
        ..moveTo(4.6, 7.2)
        ..lineTo(19.4, 7.2);
      c.drawPath(lid, s);
      c.drawPath(
        Path()
          ..moveTo(9.0, 7.0)
          ..lineTo(9.6, 4.8)
          ..quadraticBezierTo(10.0, 3.6, 11.2, 3.6)
          ..lineTo(12.8, 3.6)
          ..quadraticBezierTo(14.0, 3.6, 14.4, 4.8)
          ..lineTo(15.0, 7.0),
        s,
      );
      final bin = Path()
        ..moveTo(6.6, 7.4)
        ..lineTo(7.5, 17.8)
        ..arcToPoint(const Offset(10.4, 20.4), radius: const Radius.circular(3.0), clockwise: false)
        ..lineTo(13.6, 20.4)
        ..arcToPoint(const Offset(16.5, 17.8), radius: const Radius.circular(3.0), clockwise: false)
        ..lineTo(17.4, 7.4);
      if (!p.filled) c.drawPath(bin, p.wash);
      c.drawPath(bin, s);
      c.drawLine(const Offset(10.2, 11.2), const Offset(10.4, 16.4), t);
      c.drawLine(const Offset(13.8, 11.2), const Offset(13.6, 16.4), t);
      return true;

    case 'deleteSweep':
      c.drawLine(const Offset(3.4, 8.0), const Offset(15.4, 8.0), s);
      final bin = RRect.fromRectAndCorners(
        const Rect.fromLTWH(4.8, 8.2, 9.2, 11.4),
        bottomLeft: const Radius.circular(2.8),
        bottomRight: const Radius.circular(2.8),
      );
      p.drawSculptedRRect(bin);
      c.drawLine(const Offset(7.8, 5.2), const Offset(11.0, 5.2), s);
      // Sweep lines on the right.
      c.drawLine(const Offset(17.4, 10.2), const Offset(20.6, 10.2), s);
      c.drawLine(const Offset(17.4, 14.0), const Offset(20.0, 14.0), s);
      c.drawLine(const Offset(17.4, 17.8), const Offset(18.8, 17.8), s);
      return true;

    // Tilted studio-light magnifying lens with gentle reflection glint.
    case 'search':
      p.drawSculptedCircle(const Offset(10.8, 10.8), 6.5);
      // Top-left studio reflection arc inside the glass.
      c.drawArc(
        Rect.fromCircle(center: const Offset(10.8, 10.8), radius: 3.9),
        math.pi * 1.08,
        math.pi * 0.42,
        false,
        t,
      );
      // Chunky detached handle.
      c.drawLine(const Offset(16.0, 16.0), const Offset(20.2, 20.2), s);
      return true;

    case 'searchOff':
      p.drawSculptedCircle(const Offset(10.8, 10.8), 6.5);
      c.drawLine(const Offset(8.6, 8.6), const Offset(13.0, 13.0), t);
      c.drawLine(const Offset(13.0, 8.6), const Offset(8.6, 13.0), t);
      c.drawLine(const Offset(16.0, 16.0), const Offset(20.2, 20.2), s);
      return true;

    case 'refresh':
    case 'sync':
      c.drawArc(
        Rect.fromCircle(center: const Offset(12.0, 12.0), radius: 7.4),
        math.pi * 0.20,
        math.pi * 1.55,
        false,
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(17.3, 3.5)
          ..lineTo(17.3, 6.9)
          ..lineTo(13.9, 6.9),
        s,
      );
      return true;

    case 'replay':
      c.drawArc(
        Rect.fromCircle(center: const Offset(12.0, 12.0), radius: 7.4),
        math.pi * 0.80,
        -math.pi * 1.55,
        false,
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(6.7, 3.5)
          ..lineTo(6.7, 6.9)
          ..lineTo(10.1, 6.9),
        s,
      );
      return true;

    case 'restore':
    case 'history':
      c.drawArc(
        Rect.fromCircle(center: const Offset(12.2, 12.0), radius: 7.8),
        -math.pi * 0.65,
        math.pi * 1.62,
        false,
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(4.6, 5.2)
          ..lineTo(4.6, 9.6)
          ..lineTo(9.0, 9.6),
        s,
      );
      c.drawLine(const Offset(12.2, 8.0), const Offset(12.2, 12.4), s);
      c.drawLine(const Offset(12.2, 12.4), const Offset(15.2, 14.2), s);
      return true;

    case 'play':
      // Optically nudged slightly right per sumi geometry rules!
      final tri = Path()
        ..moveTo(8.0, 5.2)
        ..quadraticBezierTo(8.0, 3.8, 9.4, 4.6)
        ..lineTo(19.0, 10.6)
        ..quadraticBezierTo(20.4, 11.6, 19.0, 12.6)
        ..lineTo(9.4, 18.8)
        ..quadraticBezierTo(8.0, 19.6, 8.0, 18.2)
        ..close();
      p.drawSculptedPath(tri);
      return true;

    case 'swap':
      c.drawLine(const Offset(4.4, 8.6), const Offset(19.4, 8.6), s);
      c.drawPath(
        Path()
          ..moveTo(15.8, 5.0)
          ..lineTo(19.6, 8.6)
          ..lineTo(15.8, 12.2),
        s,
      );
      c.drawLine(const Offset(19.6, 15.4), const Offset(4.6, 15.4), s);
      c.drawPath(
        Path()
          ..moveTo(8.2, 11.8)
          ..lineTo(4.4, 15.4)
          ..lineTo(8.2, 19.0),
        s,
      );
      return true;

    case 'selectAll':
      // Four soft rounded corner brackets + inner highlight bar.
      final box = RRect.fromRectAndRadius(
        const Rect.fromLTWH(7.2, 7.2, 9.6, 9.6),
        const Radius.circular(2.2),
      );
      c.drawRRect(box, p.wash);
      c.drawLine(const Offset(9.4, 10.4), const Offset(14.6, 10.4), t);
      c.drawLine(const Offset(9.4, 13.6), const Offset(13.2, 13.6), t);
      // Corner L-brackets
      c.drawPath(Path()..moveTo(4.0, 8.0)..lineTo(4.0, 5.6)..quadraticBezierTo(4.0, 4.0, 5.6, 4.0)..lineTo(8.0, 4.0), s);
      c.drawPath(Path()..moveTo(16.0, 4.0)..lineTo(18.4, 4.0)..quadraticBezierTo(20.0, 4.0, 20.0, 5.6)..lineTo(20.0, 8.0), s);
      c.drawPath(Path()..moveTo(20.0, 16.0)..lineTo(20.0, 18.4)..quadraticBezierTo(20.0, 20.0, 18.4, 20.0)..lineTo(16.0, 20.0), s);
      c.drawPath(Path()..moveTo(8.0, 20.0)..lineTo(5.6, 20.0)..quadraticBezierTo(4.0, 20.0, 4.0, 18.4)..lineTo(4.0, 16.0), s);
      return true;

    case 'pin':
      final head = Path()
        ..moveTo(9.4, 4.2)
        ..lineTo(14.6, 4.2)
        ..lineTo(14.2, 10.4)
        ..lineTo(17.4, 13.6)
        ..lineTo(6.6, 13.6)
        ..lineTo(9.8, 10.4)
        ..close();
      p.drawSculptedPath(head);
      c.drawLine(const Offset(12.0, 13.8), const Offset(12.0, 20.4), s);
      return true;

    case 'pinOff':
      c.drawLine(const Offset(4.4, 4.4), const Offset(19.6, 19.6), s);
      final head = Path()
        ..moveTo(9.6, 4.4)
        ..lineTo(14.8, 4.4)
        ..lineTo(14.4, 10.2)
        ..lineTo(17.2, 13.4)
        ..lineTo(15.2, 13.4);
      c.drawPath(head, s);
      c.drawLine(const Offset(12.0, 14.0), const Offset(12.0, 20.2), s);
      c.drawLine(const Offset(6.8, 13.4), const Offset(11.0, 13.4), s);
      return true;

    case 'archive':
      final lid = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 4.4, 17.2, 4.4),
        const Radius.circular(1.8),
      );
      p.drawSculptedRRect(lid);
      final box = RRect.fromRectAndCorners(
        const Rect.fromLTWH(4.6, 8.8, 14.8, 11.0),
        bottomLeft: const Radius.circular(3.0),
        bottomRight: const Radius.circular(3.0),
      );
      p.drawSculptedRRect(box, skipWash: true);
      c.drawLine(const Offset(9.8, 13.0), const Offset(14.2, 13.0), s);
      return true;

    case 'unarchive':
      final lid = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 4.4, 17.2, 4.4),
        const Radius.circular(1.8),
      );
      p.drawSculptedRRect(lid);
      final box = RRect.fromRectAndCorners(
        const Rect.fromLTWH(4.6, 8.8, 14.8, 11.0),
        bottomLeft: const Radius.circular(3.0),
        bottomRight: const Radius.circular(3.0),
      );
      c.drawRRect(box, s);
      c.drawLine(const Offset(12.0, 17.0), const Offset(12.0, 11.4), s);
      c.drawPath(
        Path()
          ..moveTo(9.2, 13.8)
          ..lineTo(12.0, 11.0)
          ..lineTo(14.8, 13.8),
        s,
      );
      return true;

    case 'download':
      c.drawLine(const Offset(12.0, 4.4), const Offset(12.0, 14.8), s);
      c.drawPath(
        Path()
          ..moveTo(7.4, 10.6)
          ..quadraticBezierTo(10.0, 13.2, 12.0, 15.0)
          ..quadraticBezierTo(14.0, 13.2, 16.6, 10.6),
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(4.2, 15.6)
          ..lineTo(4.2, 17.2)
          ..arcToPoint(const Offset(6.8, 19.8), radius: const Radius.circular(2.6), clockwise: false)
          ..lineTo(17.2, 19.8)
          ..arcToPoint(const Offset(19.8, 17.2), radius: const Radius.circular(2.6), clockwise: false)
          ..lineTo(19.8, 15.6),
        s,
      );
      return true;

    case 'uploadFile':
      final doc = Path()
        ..moveTo(13.8, 3.6)
        ..lineTo(7.8, 3.6)
        ..arcToPoint(const Offset(5.2, 6.2), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(5.2, 17.8)
        ..arcToPoint(const Offset(7.8, 20.4), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(16.2, 20.4)
        ..arcToPoint(const Offset(18.8, 17.8), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(18.8, 8.6)
        ..close();
      p.drawSculptedPath(doc);
      c.drawPath(Path()..moveTo(13.8, 3.8)..lineTo(13.8, 7.4)..quadraticBezierTo(13.8, 8.6, 15.0, 8.6)..lineTo(18.6, 8.6), t);
      c.drawLine(const Offset(12.0, 16.8), const Offset(12.0, 10.6), s);
      c.drawPath(
        Path()
          ..moveTo(9.2, 13.2)
          ..lineTo(12.0, 10.4)
          ..lineTo(14.8, 13.2),
        s,
      );
      return true;

    case 'fileDownload':
      final doc = Path()
        ..moveTo(13.8, 3.6)
        ..lineTo(7.8, 3.6)
        ..arcToPoint(const Offset(5.2, 6.2), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(5.2, 17.8)
        ..arcToPoint(const Offset(7.8, 20.4), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(16.2, 20.4)
        ..arcToPoint(const Offset(18.8, 17.8), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(18.8, 8.6)
        ..close();
      p.drawSculptedPath(doc);
      c.drawPath(Path()..moveTo(13.8, 3.8)..lineTo(13.8, 7.4)..quadraticBezierTo(13.8, 8.6, 15.0, 8.6)..lineTo(18.6, 8.6), t);
      c.drawLine(const Offset(12.0, 10.2), const Offset(12.0, 16.4), s);
      c.drawPath(
        Path()
          ..moveTo(9.2, 13.8)
          ..lineTo(12.0, 16.6)
          ..lineTo(14.8, 13.8),
        s,
      );
      return true;

    case 'fileUpload':
      final doc = Path()
        ..moveTo(13.8, 3.6)
        ..lineTo(7.8, 3.6)
        ..arcToPoint(const Offset(5.2, 6.2), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(5.2, 17.8)
        ..arcToPoint(const Offset(7.8, 20.4), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(16.2, 20.4)
        ..arcToPoint(const Offset(18.8, 17.8), radius: const Radius.circular(2.6), clockwise: false)
        ..lineTo(18.8, 8.6)
        ..close();
      p.drawSculptedPath(doc);
      c.drawPath(Path()..moveTo(13.8, 3.8)..lineTo(13.8, 7.4)..quadraticBezierTo(13.8, 8.6, 15.0, 8.6)..lineTo(18.6, 8.6), t);
      c.drawLine(const Offset(12.0, 16.6), const Offset(12.0, 10.4), s);
      c.drawPath(
        Path()
          ..moveTo(9.2, 13.0)
          ..lineTo(12.0, 10.2)
          ..lineTo(14.8, 13.0),
        s,
      );
      return true;

    case 'downloadDone':
    case 'cloudDone':
      final cloud = Path()
        ..moveTo(7.2, 17.8)
        ..lineTo(16.8, 17.8)
        ..cubicTo(19.6, 17.8, 21.2, 15.8, 21.2, 13.6)
        ..cubicTo(21.2, 11.4, 19.6, 9.8, 17.6, 9.6)
        ..cubicTo(17.0, 6.2, 14.2, 4.2, 11.2, 4.8)
        ..cubicTo(8.4, 5.4, 6.8, 7.6, 6.6, 9.8)
        ..cubicTo(4.2, 10.0, 2.8, 11.8, 2.8, 13.8)
        ..cubicTo(2.8, 16.0, 4.6, 17.8, 7.2, 17.8)
        ..close();
      p.drawSculptedPath(cloud);
      c.drawPath(
        Path()
          ..moveTo(8.8, 12.6)
          ..lineTo(11.0, 14.8)
          ..lineTo(15.4, 10.2),
        s,
      );
      return true;

    case 'attach':
      final clip = Path()
        ..moveTo(19.2, 11.0)
        ..lineTo(11.4, 18.8)
        ..cubicTo(9.4, 20.8, 6.2, 20.8, 4.4, 19.0)
        ..cubicTo(2.6, 17.2, 2.6, 14.0, 4.4, 12.0)
        ..lineTo(13.0, 3.6)
        ..cubicTo(14.4, 2.2, 16.6, 2.2, 18.0, 3.6)
        ..cubicTo(19.4, 5.0, 19.4, 7.2, 18.0, 8.6)
        ..lineTo(9.4, 17.0)
        ..cubicTo(8.6, 17.8, 7.4, 17.8, 6.8, 17.0)
        ..cubicTo(6.0, 16.2, 6.0, 15.0, 6.8, 14.2)
        ..lineTo(14.2, 6.8);
      c.drawPath(clip, s);
      return true;

    case 'camera':
      final body = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.0, 6.8, 18.0, 12.6),
        const Radius.circular(3.6),
      );
      p.drawSculptedRRect(body);
      c.drawPath(
        Path()
          ..moveTo(8.0, 6.8)
          ..lineTo(9.4, 4.6)
          ..lineTo(14.6, 4.6)
          ..lineTo(16.0, 6.8),
        s,
      );
      c.drawCircle(const Offset(12.0, 13.0), 3.4, s);
      c.drawCircle(const Offset(17.6, 10.0), 0.85, f);
      return true;

    case 'gallery':
      final back = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.2, 6.8, 14.4, 12.4),
        const Radius.circular(2.8),
      );
      c.drawRRect(back, t);
      final front = RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.4, 4.4, 14.6, 12.6),
        const Radius.circular(3.0),
      );
      p.drawSculptedRRect(front);
      c.drawCircle(const Offset(10.6, 8.4), 1.4, f);
      c.drawPath(
        Path()
          ..moveTo(7.4, 15.6)
          ..lineTo(11.4, 11.8)
          ..lineTo(14.2, 14.4)
          ..lineTo(16.8, 11.6)
          ..lineTo(20.0, 15.0),
        t,
      );
      return true;

    case 'infinity':
      final loop = Path()
        ..moveTo(12.0, 12.0)
        ..cubicTo(9.6, 7.6, 3.6, 7.8, 3.6, 12.0)
        ..cubicTo(3.6, 16.2, 9.6, 16.4, 12.0, 12.0)
        ..cubicTo(14.4, 7.6, 20.4, 7.8, 20.4, 12.0)
        ..cubicTo(20.4, 16.2, 14.4, 16.4, 12.0, 12.0);
      c.drawPath(loop, s);
      return true;

    case 'hourglass':
      c.drawLine(const Offset(6.2, 3.6), const Offset(17.8, 3.6), s);
      c.drawLine(const Offset(6.2, 20.4), const Offset(17.8, 20.4), s);
      final glass = Path()
        ..moveTo(7.4, 3.8)
        ..cubicTo(7.4, 9.2, 11.6, 10.6, 12.0, 12.0)
        ..cubicTo(12.4, 10.6, 16.6, 9.2, 16.6, 3.8)
        ..moveTo(7.4, 20.2)
        ..cubicTo(7.4, 14.8, 11.6, 13.4, 12.0, 12.0)
        ..cubicTo(12.4, 13.4, 16.6, 14.8, 16.6, 20.2);
      c.drawPath(glass, s);
      // Soft sand bed bottom.
      final sand = Path()
        ..moveTo(9.0, 19.6)
        ..quadraticBezierTo(12.0, 15.8, 15.0, 19.6)
        ..close();
      c.drawPath(sand, p.wash);
      return true;

    case 'moreTime':
      p.drawSculptedCircle(const Offset(11.4, 12.2), 7.8);
      c.drawLine(const Offset(11.4, 8.2), const Offset(11.4, 12.4), s);
      c.drawLine(const Offset(11.4, 12.4), const Offset(14.4, 14.0), s);
      c.drawLine(const Offset(18.6, 4.4), const Offset(18.6, 8.4), s);
      c.drawLine(const Offset(16.6, 6.4), const Offset(20.6, 6.4), s);
      return true;

    default:
      return false;
  }
}
