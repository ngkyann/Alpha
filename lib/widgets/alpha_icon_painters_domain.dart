import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'alpha_icon_painters_brand.dart';

/// AI, engineering, security, status, file, and media glyphs on Alpha's 24×24
/// sculpted rounded grid.
bool paintDomainGlyph(String name, AlphaPainterCtx p) {
  final c = p.canvas;
  final s = p.stroke;
  final t = p.thin;
  final f = p.fill;

  switch (name) {
    case 'sparkles':
    case 'wand':
      final star = Path()
        ..moveTo(11.0, 3.6)
        ..cubicTo(11.6, 8.2, 13.8, 10.4, 18.4, 11.0)
        ..cubicTo(13.8, 11.6, 11.6, 13.8, 11.0, 18.4)
        ..cubicTo(10.4, 13.8, 8.2, 11.6, 3.6, 11.0)
        ..cubicTo(8.2, 10.4, 10.4, 8.2, 11.0, 3.6)
        ..close();
      p.drawSculptedPath(star);
      c.drawCircle(const Offset(18.8, 5.4), 1.35, f);
      c.drawCircle(const Offset(5.6, 18.6), 1.1, f);
      return true;

    case 'bot':
      final head = RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.0, 7.6, 16.0, 11.8),
        const Radius.circular(4.4),
      );
      p.drawSculptedRRect(head);
      c.drawLine(const Offset(12.0, 7.4), const Offset(12.0, 4.4), s);
      c.drawCircle(const Offset(12.0, 3.6), 1.15, f);
      c.drawCircle(const Offset(9.2, 13.4), 1.35, f);
      c.drawCircle(const Offset(14.8, 13.4), 1.35, f);
      c.drawLine(const Offset(2.2, 13.4), const Offset(3.8, 13.4), t);
      c.drawLine(const Offset(20.2, 13.4), const Offset(21.8, 13.4), t);
      return true;

    case 'memory':
      final chip = RRect.fromRectAndRadius(
        const Rect.fromLTWH(5.8, 5.8, 12.4, 12.4),
        const Radius.circular(3.0),
      );
      p.drawSculptedRRect(chip);
      final core = RRect.fromRectAndRadius(
        const Rect.fromLTWH(9.6, 9.6, 4.8, 4.8),
        const Radius.circular(1.2),
      );
      c.drawRRect(core, t);
      for (final pos in [9.2, 14.8]) {
        c.drawLine(Offset(pos, 2.8), Offset(pos, 5.6), s);
        c.drawLine(Offset(pos, 18.4), Offset(pos, 21.2), s);
        c.drawLine(Offset(2.8, pos), Offset(5.6, pos), s);
        c.drawLine(Offset(18.4, pos), Offset(21.2, pos), s);
      }
      return true;

    case 'fork':
      c.drawCircle(const Offset(12.0, 18.2), 2.1, f);
      c.drawLine(const Offset(12.0, 16.0), const Offset(12.0, 11.4), s);
      c.drawPath(
        Path()
          ..moveTo(12.0, 11.4)
          ..quadraticBezierTo(12.0, 8.6, 6.8, 6.6),
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(12.0, 11.4)
          ..quadraticBezierTo(12.0, 8.6, 17.2, 6.6),
        s,
      );
      p.drawSculptedCircle(const Offset(6.4, 6.0), 2.1);
      p.drawSculptedCircle(const Offset(17.6, 6.0), 2.1);
      return true;

    case 'balance':
      c.drawLine(const Offset(12.0, 4.4), const Offset(12.0, 19.6), s);
      c.drawLine(const Offset(8.2, 19.6), const Offset(15.8, 19.6), s);
      c.drawLine(const Offset(4.4, 7.6), const Offset(19.6, 7.6), s);
      c.drawPath(
        Path()
          ..moveTo(4.0, 14.4)
          ..quadraticBezierTo(6.4, 17.4, 8.8, 14.4)
          ..lineTo(6.4, 7.8)
          ..close(),
        p.wash,
      );
      c.drawPath(
        Path()
          ..moveTo(15.2, 14.4)
          ..quadraticBezierTo(17.6, 17.4, 20.0, 14.4)
          ..lineTo(17.6, 7.8)
          ..close(),
        p.wash,
      );
      c.drawPath(Path()..moveTo(6.4, 7.8)..lineTo(4.0, 14.2)..quadraticBezierTo(6.4, 16.8, 8.8, 14.2)..close(), s);
      c.drawPath(Path()..moveTo(17.6, 7.8)..lineTo(15.2, 14.2)..quadraticBezierTo(17.6, 16.8, 20.0, 14.2)..close(), s);
      return true;

    case 'bolt':
      final zig = Path()
        ..moveTo(13.2, 3.2)
        ..lineTo(5.6, 13.0)
        ..lineTo(11.4, 13.0)
        ..lineTo(10.6, 20.8)
        ..lineTo(18.4, 10.6)
        ..lineTo(12.6, 10.6)
        ..close();
      p.drawSculptedPath(zig);
      return true;

    case 'reasoning':
    case 'lightbulb':
      final bulb = Path()
        ..moveTo(9.2, 16.2)
        ..cubicTo(6.4, 14.6, 5.6, 10.8, 7.2, 7.8)
        ..cubicTo(8.8, 4.6, 15.2, 4.6, 16.8, 7.8)
        ..cubicTo(18.4, 10.8, 17.6, 14.6, 14.8, 16.2)
        ..close();
      p.drawSculptedPath(bulb);
      c.drawLine(const Offset(9.4, 18.4), const Offset(14.6, 18.4), s);
      c.drawLine(const Offset(10.4, 20.6), const Offset(13.6, 20.6), s);
      c.drawLine(const Offset(12.0, 10.2), const Offset(12.0, 13.4), t);
      return true;

    case 'summarize':
    case 'shortText':
      c.drawLine(const Offset(4.4, 7.4), const Offset(19.6, 7.4), s);
      c.drawLine(const Offset(4.4, 12.0), const Offset(16.8, 12.0), s);
      c.drawLine(const Offset(4.4, 16.6), const Offset(12.4, 16.6), s);
      return true;

    case 'explore':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.6);
      final needle = Path()
        ..moveTo(15.6, 8.4)
        ..lineTo(13.4, 13.4)
        ..lineTo(8.4, 15.6)
        ..lineTo(10.6, 10.6)
        ..close();
      c.drawPath(needle, s);
      c.drawCircle(const Offset(12.0, 12.0), 1.0, f);
      return true;

    case 'webSearch':
    case 'language':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.6);
      c.drawOval(const Rect.fromLTWH(8.2, 3.6, 7.6, 16.8), t);
      c.drawLine(const Offset(3.8, 12.0), const Offset(20.2, 12.0), t);
      return true;

    case 'voice':
      c.drawLine(const Offset(4.4, 10.6), const Offset(4.4, 13.4), s);
      c.drawLine(const Offset(8.2, 7.2), const Offset(8.2, 16.8), s);
      c.drawLine(const Offset(12.0, 4.4), const Offset(12.0, 19.6), s);
      c.drawLine(const Offset(15.8, 8.0), const Offset(15.8, 16.0), s);
      c.drawLine(const Offset(19.6, 10.4), const Offset(19.6, 13.6), s);
      return true;

    case 'target':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 7.4);
      c.drawCircle(const Offset(12.0, 12.0), 2.1, f);
      c.drawLine(const Offset(12.0, 2.6), const Offset(12.0, 6.2), s);
      c.drawLine(const Offset(12.0, 17.8), const Offset(12.0, 21.4), s);
      c.drawLine(const Offset(2.6, 12.0), const Offset(6.2, 12.0), s);
      c.drawLine(const Offset(17.8, 12.0), const Offset(21.4, 12.0), s);
      return true;

    case 'hub':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 2.8);
      for (final node in const [
        Offset(12.0, 4.6),
        Offset(5.4, 17.4),
        Offset(18.6, 17.4),
      ]) {
        c.drawLine(const Offset(12.0, 12.0), node, t);
        p.drawSculptedCircle(node, 2.1);
      }
      return true;

    // Interlocking modular rounded tiles (clean alternative to jagged puzzle piece!).
    case 'plugin':
      final tileA = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.8, 3.8, 8.4, 8.4),
        const Radius.circular(2.6),
      );
      final tileB = RRect.fromRectAndRadius(
        const Rect.fromLTWH(11.8, 11.8, 8.4, 8.4),
        const Radius.circular(2.6),
      );
      p.drawSculptedRRect(tileA);
      p.drawSculptedRRect(tileB);
      c.drawCircle(const Offset(16.6, 7.4), 2.8, s);
      c.drawCircle(const Offset(7.4, 16.6), 1.4, f);
      return true;

    case 'layers':
      final top = Path()
        ..moveTo(12.0, 4.0)
        ..lineTo(20.4, 8.4)
        ..lineTo(12.0, 12.8)
        ..lineTo(3.6, 8.4)
        ..close();
      p.drawSculptedPath(top);
      c.drawPath(
        Path()
          ..moveTo(3.8, 12.8)
          ..lineTo(12.0, 17.0)
          ..lineTo(20.2, 12.8),
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(3.8, 16.6)
          ..lineTo(12.0, 20.6)
          ..lineTo(20.2, 16.6),
        t,
      );
      return true;

    case 'category':
      for (final rect in const [
        Rect.fromLTWH(4.0, 4.0, 6.8, 6.8),
        Rect.fromLTWH(13.2, 4.0, 6.8, 6.8),
        Rect.fromLTWH(4.0, 13.2, 6.8, 6.8),
        Rect.fromLTWH(13.2, 13.2, 6.8, 6.8),
      ]) {
        p.drawSculptedRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2.2)));
      }
      return true;

    case 'code':
      c.drawPath(
        Path()
          ..moveTo(8.2, 7.6)
          ..lineTo(3.8, 12.0)
          ..lineTo(8.2, 16.4),
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(15.8, 7.6)
          ..lineTo(20.2, 12.0)
          ..lineTo(15.8, 16.4),
        s,
      );
      c.drawLine(const Offset(13.4, 5.6), const Offset(10.6, 18.4), t);
      return true;

    case 'developerMode':
      final term = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 4.8, 17.2, 14.4),
        const Radius.circular(3.6),
      );
      p.drawSculptedRRect(term);
      c.drawPath(
        Path()
          ..moveTo(7.4, 9.6)
          ..lineTo(10.4, 12.0)
          ..lineTo(7.4, 14.4),
        s,
      );
      c.drawLine(const Offset(12.4, 14.4), const Offset(16.4, 14.4), s);
      return true;

    case 'api':
      final node = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 5.6, 17.2, 12.8),
        const Radius.circular(3.4),
      );
      p.drawSculptedRRect(node);
      c.drawLine(const Offset(8.0, 9.8), const Offset(8.0, 14.2), s);
      c.drawLine(const Offset(12.0, 8.8), const Offset(12.0, 15.2), s);
      c.drawLine(const Offset(16.0, 10.6), const Offset(16.0, 13.4), s);
      return true;

    case 'server':
      final top = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.8, 4.4, 16.4, 6.2),
        const Radius.circular(2.4),
      );
      final bot = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.8, 13.4, 16.4, 6.2),
        const Radius.circular(2.4),
      );
      p.drawSculptedRRect(top);
      p.drawSculptedRRect(bot);
      c.drawCircle(const Offset(7.4, 7.5), 1.0, f);
      c.drawCircle(const Offset(7.4, 16.5), 1.0, f);
      c.drawLine(const Offset(11.6, 7.5), const Offset(16.8, 7.5), t);
      c.drawLine(const Offset(11.6, 16.5), const Offset(16.8, 16.5), t);
      return true;

    case 'analytics':
    case 'stats':
      final frame = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 4.0, 17.2, 16.0),
        const Radius.circular(3.4),
      );
      c.drawRRect(frame, p.wash);
      c.drawLine(const Offset(4.2, 19.2), const Offset(19.8, 19.2), t);
      c.drawLine(const Offset(7.4, 16.4), const Offset(7.4, 12.2), s);
      c.drawLine(const Offset(12.0, 16.4), const Offset(12.0, 6.8), s);
      c.drawLine(const Offset(16.6, 16.4), const Offset(16.6, 9.6), s);
      return true;

    case 'storage':
      final drive = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.6, 5.4, 16.8, 13.2),
        const Radius.circular(3.4),
      );
      p.drawSculptedRRect(drive);
      c.drawLine(const Offset(3.8, 13.0), const Offset(20.2, 13.0), t);
      c.drawCircle(const Offset(7.6, 15.8), 1.0, f);
      c.drawLine(const Offset(11.2, 15.8), const Offset(16.6, 15.8), t);
      return true;

    case 'database':
      c.drawOval(const Rect.fromLTWH(4.8, 3.8, 14.4, 4.8), p.wash);
      c.drawOval(const Rect.fromLTWH(4.8, 3.8, 14.4, 4.8), s);
      c.drawLine(const Offset(4.8, 6.2), const Offset(4.8, 17.8), s);
      c.drawLine(const Offset(19.2, 6.2), const Offset(19.2, 17.8), s);
      c.drawArc(const Rect.fromLTWH(4.8, 9.6, 14.4, 4.8), 0, math.pi, false, t);
      c.drawArc(const Rect.fromLTWH(4.8, 15.4, 14.4, 4.8), 0, math.pi, false, s);
      return true;

    case 'rule':
      for (final y in [7.4, 12.0, 16.6]) {
        c.drawLine(Offset(11.4, y), Offset(19.8, y), s);
        c.drawPath(
          Path()
            ..moveTo(4.2, y - 0.2)
            ..lineTo(6.0, y + 1.6)
            ..lineTo(8.8, y - 1.6),
          t,
        );
      }
      return true;

    case 'tag':
    case 'label':
      final body = Path()
        ..moveTo(4.4, 11.4)
        ..lineTo(4.4, 6.6)
        ..arcToPoint(const Offset(6.6, 4.4), radius: const Radius.circular(2.2))
        ..lineTo(11.4, 4.4)
        ..lineTo(19.6, 12.6)
        ..quadraticBezierTo(20.6, 13.6, 19.6, 14.6)
        ..lineTo(14.6, 19.6)
        ..quadraticBezierTo(13.6, 20.6, 12.6, 19.6)
        ..close();
      p.drawSculptedPath(body);
      c.drawCircle(const Offset(8.6, 8.6), 1.3, f);
      return true;

    case 'keyboard':
      final kb = RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.8, 6.2, 18.4, 11.6),
        const Radius.circular(3.0),
      );
      p.drawSculptedRRect(kb);
      for (final x in [6.8, 10.2, 13.6, 17.0]) {
        c.drawCircle(Offset(x, 10.2), 0.75, f);
      }
      c.drawLine(const Offset(7.2, 14.4), const Offset(16.8, 14.4), s);
      return true;

    case 'link':
      c.drawArc(const Rect.fromLTWH(3.0, 8.2, 9.6, 7.6), math.pi * 0.5, math.pi, false, s);
      c.drawArc(const Rect.fromLTWH(11.4, 8.2, 9.6, 7.6), -math.pi * 0.5, math.pi, false, s);
      c.drawLine(const Offset(8.6, 12.0), const Offset(15.4, 12.0), s);
      return true;

    case 'linkOff':
      c.drawArc(const Rect.fromLTWH(3.0, 8.2, 8.6, 7.6), math.pi * 0.5, math.pi, false, s);
      c.drawArc(const Rect.fromLTWH(12.4, 8.2, 8.6, 7.6), -math.pi * 0.5, math.pi, false, s);
      c.drawLine(const Offset(5.2, 5.2), const Offset(18.8, 18.8), s);
      return true;

    case 'keyOff':
      p.drawSculptedCircle(const Offset(7.8, 14.4), 3.8);
      c.drawLine(const Offset(10.8, 12.0), const Offset(19.2, 5.6), s);
      c.drawLine(const Offset(16.8, 7.4), const Offset(18.6, 9.6), s);
      c.drawLine(const Offset(4.4, 4.4), const Offset(19.6, 19.6), s);
      return true;

    case 'palette':
      final pal = Path()
        ..moveTo(12.0, 3.6)
        ..cubicTo(16.8, 3.6, 20.4, 7.0, 20.4, 11.4)
        ..cubicTo(20.4, 14.2, 18.4, 15.2, 16.4, 15.0)
        ..cubicTo(14.8, 14.8, 13.8, 15.8, 14.2, 17.2)
        ..cubicTo(14.8, 19.0, 13.6, 20.4, 11.6, 20.4)
        ..cubicTo(6.8, 20.4, 3.6, 16.8, 3.6, 12.0)
        ..cubicTo(3.6, 7.2, 7.2, 3.6, 12.0, 3.6)
        ..close();
      p.drawSculptedPath(pal);
      for (final dot in const [
        Offset(8.2, 10.6),
        Offset(10.8, 7.6),
        Offset(15.0, 8.8),
      ]) {
        c.drawCircle(dot, 1.1, f);
      }
      return true;

    case 'themeSystem':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.2);
      final half = Path()
        ..moveTo(12.0, 4.0)
        ..arcToPoint(const Offset(12.0, 20.0), radius: const Radius.circular(8.0))
        ..close();
      c.drawPath(half, f);
      return true;

    case 'key':
      p.drawSculptedCircle(const Offset(7.8, 14.4), 4.1);
      c.drawCircle(const Offset(7.0, 15.0), 1.0, f);
      c.drawLine(const Offset(11.1, 11.8), const Offset(19.8, 5.2), s);
      c.drawLine(const Offset(17.1, 7.2), const Offset(19.1, 9.7), s);
      c.drawLine(const Offset(14.6, 9.1), const Offset(16.2, 11.0), s);
      return true;

    case 'paid':
      final note = RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.8, 5.8, 18.4, 12.4),
        const Radius.circular(3.8),
      );
      p.drawSculptedRRect(note);
      c.drawCircle(const Offset(12.0, 12.0), 2.8, s);
      return true;

    case 'free':
    case 'moneyOff':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.4);
      // Crossed dollar mark distinguishing free / no-cost from verified check.
      c.drawLine(const Offset(12.0, 6.8), const Offset(12.0, 17.2), t);
      c.drawPath(
        Path()
          ..moveTo(14.6, 9.1)
          ..cubicTo(14.0, 7.9, 9.6, 7.9, 9.6, 9.9)
          ..cubicTo(9.6, 11.7, 14.6, 11.7, 14.6, 14.0)
          ..cubicTo(14.6, 16.0, 9.8, 16.0, 9.3, 14.7),
        t,
      );
      c.drawLine(const Offset(5.8, 5.8), const Offset(18.2, 18.2), s);
      return true;

    case 'verified':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.4);
      c.drawPath(
        Path()
          ..moveTo(8.4, 12.2)
          ..lineTo(10.8, 14.6)
          ..lineTo(15.8, 9.4),
        s,
      );
      return true;

    case 'lock':
      final body = RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.8, 10.6, 14.4, 9.8),
        const Radius.circular(3.2),
      );
      p.drawSculptedRRect(body);
      c.drawPath(
        Path()
          ..moveTo(8.0, 10.6)
          ..lineTo(8.0, 8.0)
          ..arcToPoint(const Offset(16.0, 8.0), radius: const Radius.circular(4.0))
          ..lineTo(16.0, 10.6),
        s,
      );
      c.drawCircle(const Offset(12.0, 15.2), 1.25, f);
      return true;

    case 'shield':
      final shield = Path()
        ..moveTo(12.0, 3.4)
        ..lineTo(19.0, 6.2)
        ..lineTo(19.0, 11.6)
        ..cubicTo(19.0, 16.0, 15.8, 18.8, 12.0, 20.6)
        ..cubicTo(8.2, 18.8, 5.0, 16.0, 5.0, 11.6)
        ..lineTo(5.0, 6.2)
        ..close();
      p.drawSculptedPath(shield);
      return true;

    case 'shieldCheck':
      final shield = Path()
        ..moveTo(12.0, 3.4)
        ..lineTo(19.0, 6.2)
        ..lineTo(19.0, 11.6)
        ..cubicTo(19.0, 16.0, 15.8, 18.8, 12.0, 20.6)
        ..cubicTo(8.2, 18.8, 5.0, 16.0, 5.0, 11.6)
        ..lineTo(5.0, 6.2)
        ..close();
      p.drawSculptedPath(shield);
      c.drawPath(
        Path()
          ..moveTo(8.8, 12.0)
          ..lineTo(11.0, 14.2)
          ..lineTo(15.4, 9.6),
        s,
      );
      return true;

    case 'privacy':
      final shield = Path()
        ..moveTo(12.0, 3.4)
        ..lineTo(19.0, 6.2)
        ..lineTo(19.0, 11.6)
        ..cubicTo(19.0, 16.0, 15.8, 18.8, 12.0, 20.6)
        ..cubicTo(8.2, 18.8, 5.0, 16.0, 5.0, 11.6)
        ..lineTo(5.0, 6.2)
        ..close();
      p.drawSculptedPath(shield);
      c.drawLine(const Offset(12.0, 8.8), const Offset(12.0, 12.6), s);
      c.drawCircle(const Offset(12.0, 15.4), 1.0, f);
      return true;

    case 'policy':
      final doc = RRect.fromRectAndRadius(
        const Rect.fromLTWH(5.0, 3.4, 14.0, 17.2),
        const Radius.circular(3.0),
      );
      p.drawSculptedRRect(doc);
      c.drawLine(const Offset(8.6, 8.4), const Offset(15.4, 8.4), t);
      c.drawLine(const Offset(8.6, 12.0), const Offset(15.4, 12.0), t);
      c.drawLine(const Offset(8.6, 15.6), const Offset(12.8, 15.6), t);
      return true;

    case 'terms':
      // Legal document with folded corner & bullet clauses matching fallback.
      final doc = RRect.fromRectAndRadius(
        const Rect.fromLTWH(5.0, 3.4, 14.0, 17.2),
        const Radius.circular(3.0),
      );
      p.drawSculptedRRect(doc);
      c.drawCircle(const Offset(8.6, 8.6), 0.85, f);
      c.drawLine(const Offset(10.8, 8.6), const Offset(15.8, 8.6), t);
      c.drawCircle(const Offset(8.6, 12.2), 0.85, f);
      c.drawLine(const Offset(10.8, 12.2), const Offset(15.8, 12.2), t);
      c.drawLine(const Offset(8.2, 16.0), const Offset(13.4, 16.0), t);
      return true;

    case 'book':
      final leftPage = Path()
        ..moveTo(12.0, 6.2)
        ..quadraticBezierTo(8.0, 4.4, 3.8, 5.6)
        ..lineTo(3.8, 17.8)
        ..quadraticBezierTo(8.0, 16.6, 12.0, 18.8)
        ..close();
      final rightPage = Path()
        ..moveTo(12.0, 6.2)
        ..quadraticBezierTo(16.0, 4.4, 20.2, 5.6)
        ..lineTo(20.2, 17.8)
        ..quadraticBezierTo(16.0, 16.6, 12.0, 18.8)
        ..close();
      p.drawSculptedPath(leftPage);
      p.drawSculptedPath(rightPage);
      return true;

    case 'eye':
      final eye = Path()
        ..moveTo(2.8, 12.0)
        ..cubicTo(6.0, 6.2, 18.0, 6.2, 21.2, 12.0)
        ..cubicTo(18.0, 17.8, 6.0, 17.8, 2.8, 12.0)
        ..close();
      p.drawSculptedPath(eye);
      c.drawCircle(const Offset(12.0, 12.0), 2.8, s);
      return true;

    case 'eyeOff':
      c.drawPath(
        Path()
          ..moveTo(2.8, 12.0)
          ..cubicTo(6.0, 6.6, 18.0, 6.6, 21.2, 12.0)
          ..cubicTo(18.0, 17.4, 6.0, 17.4, 2.8, 12.0),
        s,
      );
      c.drawLine(const Offset(4.4, 4.4), const Offset(19.6, 19.6), s);
      return true;

    case 'check':
      c.drawPath(
        Path()
          ..moveTo(5.0, 12.4)
          ..lineTo(9.8, 17.2)
          ..lineTo(19.2, 7.2),
        s,
      );
      return true;

    case 'checkCircle':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.6);
      c.drawPath(
        Path()
          ..moveTo(8.2, 12.2)
          ..lineTo(10.8, 14.8)
          ..lineTo(16.0, 9.4),
        s,
      );
      return true;

    case 'circle':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.2, skipWash: true);
      return true;

    case 'error':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.6);
      c.drawLine(const Offset(12.0, 7.8), const Offset(12.0, 12.8), s);
      c.drawCircle(const Offset(12.0, 16.0), 1.05, f);
      return true;

    case 'warning':
      final tri = Path()
        ..moveTo(10.4, 5.2)
        ..quadraticBezierTo(12.0, 2.8, 13.6, 5.2)
        ..lineTo(20.2, 16.8)
        ..quadraticBezierTo(21.4, 19.4, 18.6, 19.4)
        ..lineTo(5.4, 19.4)
        ..quadraticBezierTo(2.6, 19.4, 3.8, 16.8)
        ..close();
      p.drawSculptedPath(tri);
      c.drawLine(const Offset(12.0, 9.6), const Offset(12.0, 13.8), s);
      c.drawCircle(const Offset(12.0, 16.4), 1.0, f);
      return true;

    case 'info':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.6);
      c.drawCircle(const Offset(12.0, 8.2), 1.05, f);
      c.drawLine(const Offset(12.0, 11.4), const Offset(12.0, 16.2), s);
      return true;

    case 'help':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.6);
      c.drawPath(
        Path()
          ..moveTo(9.4, 9.4)
          ..cubicTo(9.6, 6.8, 14.6, 6.8, 14.6, 9.6)
          ..cubicTo(14.6, 11.6, 12.0, 11.8, 12.0, 13.6),
        s,
      );
      c.drawCircle(const Offset(12.0, 16.6), 1.0, f);
      return true;

    case 'user':
      p.drawSculptedCircle(const Offset(12.0, 8.2), 3.8);
      final shoulder = Path()
        ..moveTo(5.0, 19.6)
        ..cubicTo(5.6, 15.2, 8.2, 13.8, 12.0, 13.8)
        ..cubicTo(15.8, 13.8, 18.4, 15.2, 19.0, 19.6);
      c.drawPath(shoulder, s);
      return true;

    case 'account':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.6);
      c.drawCircle(const Offset(12.0, 9.8), 2.8, s);
      c.drawPath(
        Path()
          ..moveTo(6.8, 18.2)
          ..cubicTo(7.8, 15.0, 16.2, 15.0, 17.2, 18.2),
        s,
      );
      return true;

    case 'premium':
      p.drawSculptedCircle(const Offset(12.0, 9.4), 5.6);
      c.drawPath(
        Path()
          ..moveTo(9.0, 14.2)
          ..lineTo(7.8, 20.6)
          ..lineTo(12.0, 18.4)
          ..lineTo(16.2, 20.6)
          ..lineTo(15.0, 14.2),
        s,
      );
      return true;

    case 'file':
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
      return true;

    case 'fileText':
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
      c.drawLine(const Offset(8.6, 11.4), const Offset(15.4, 11.4), t);
      c.drawLine(const Offset(8.6, 15.0), const Offset(13.4, 15.0), t);
      return true;

    case 'filePdf':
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
      // Ribbon badge differentiating PDF documents from generic text files.
      final badge = RRect.fromRectAndRadius(
        const Rect.fromLTWH(7.2, 11.4, 9.6, 5.2),
        const Radius.circular(1.4),
      );
      c.drawRRect(badge, f);
      return true;

    case 'fileSheet':
      final sheet = RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.4, 4.2, 15.2, 15.6),
        const Radius.circular(3.0),
      );
      p.drawSculptedRRect(sheet);
      c.drawLine(const Offset(4.6, 9.8), const Offset(19.4, 9.8), t);
      c.drawLine(const Offset(10.0, 9.8), const Offset(10.0, 19.6), t);
      c.drawLine(const Offset(4.6, 14.8), const Offset(19.4, 14.8), t);
      return true;

    case 'fileSlides':
      final screen = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 4.4, 17.2, 11.6),
        const Radius.circular(2.8),
      );
      p.drawSculptedRRect(screen);
      c.drawLine(const Offset(12.0, 16.0), const Offset(12.0, 19.8), s);
      c.drawLine(const Offset(8.4, 19.8), const Offset(15.6, 19.8), s);
      return true;

    case 'image':
      final frame = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 4.4, 17.2, 15.2),
        const Radius.circular(3.4),
      );
      p.drawSculptedRRect(frame);
      c.drawCircle(const Offset(8.6, 9.2), 1.6, f);
      c.drawPath(
        Path()
          ..moveTo(4.6, 17.8)
          ..lineTo(9.8, 12.8)
          ..lineTo(13.4, 16.0)
          ..lineTo(16.6, 12.4)
          ..lineTo(19.4, 15.6),
        t,
      );
      return true;

    case 'brokenImage':
      final frame = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.4, 4.4, 17.2, 15.2),
        const Radius.circular(3.4),
      );
      p.drawSculptedRRect(frame);
      c.drawLine(const Offset(4.6, 4.6), const Offset(19.4, 19.4), s);
      return true;

    default:
      return false;
  }
}
