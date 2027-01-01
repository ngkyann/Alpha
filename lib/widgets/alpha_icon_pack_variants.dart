import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_season.dart';
import 'alpha_icon_painters_brand.dart';

/// Distinct ultra-minimal geometric glyphs for [AppIconPack.minimal].
///
/// Replaces multi-part Alpha silhouettes with completely different bare-minimum
/// drawings (dashes, hairlines, sharp V chevrons, single-stroke geometry).
/// Returns `true` when a dedicated minimal variant was painted.
bool paintMinimalGlyph(String name, AlphaPainterCtx p) {
  final c = p.canvas;
  final s = p.stroke;
  final t = p.thin;
  final f = p.fill;

  switch (name) {
    // 3 crisp hairline horizontal dashes instead of 3 dots.
    case 'more':
      c.drawLine(const Offset(4.0, 12.0), const Offset(7.2, 12.0), s);
      c.drawLine(const Offset(10.4, 12.0), const Offset(13.6, 12.0), s);
      c.drawLine(const Offset(16.8, 12.0), const Offset(20.0, 12.0), s);
      return true;

    // 2 ultra-clean equal horizontal bars instead of 3 staggered lines.
    case 'menu':
      c.drawLine(const Offset(4.5, 9.2), const Offset(19.5, 9.2), s);
      c.drawLine(const Offset(4.5, 14.8), const Offset(19.5, 14.8), s);
      return true;

    case 'menuOpen':
      c.drawLine(const Offset(4.5, 9.2), const Offset(13.5, 9.2), s);
      c.drawLine(const Offset(4.5, 14.8), const Offset(13.5, 14.8), s);
      c.drawLine(const Offset(19.0, 9.2), const Offset(16.2, 12.0), s);
      c.drawLine(const Offset(16.2, 12.0), const Offset(19.0, 14.8), s);
      return true;

    // Minimalist single sharp `<` bracket (no horizontal stem).
    case 'back':
      c.drawPath(
        Path()
          ..moveTo(15.2, 5.8)
          ..lineTo(8.8, 12.0)
          ..lineTo(15.2, 18.2),
        s,
      );
      return true;

    case 'arrowDown':
      c.drawLine(const Offset(12.0, 5.0), const Offset(12.0, 18.5), s);
      c.drawPath(
        Path()
          ..moveTo(8.2, 14.8)
          ..lineTo(12.0, 18.8)
          ..lineTo(15.8, 14.8),
        s,
      );
      return true;

    case 'arrowUp':
      c.drawLine(const Offset(12.0, 19.0), const Offset(12.0, 5.5), s);
      c.drawPath(
        Path()
          ..moveTo(8.2, 9.2)
          ..lineTo(12.0, 5.2)
          ..lineTo(15.8, 9.2),
        s,
      );
      return true;

    case 'chevronLeft':
      c.drawPath(
        Path()
          ..moveTo(14.8, 6.8)
          ..lineTo(9.2, 12.0)
          ..lineTo(14.8, 17.2),
        s,
      );
      return true;

    case 'chevronRight':
      c.drawPath(
        Path()
          ..moveTo(9.2, 6.8)
          ..lineTo(14.8, 12.0)
          ..lineTo(9.2, 17.2),
        s,
      );
      return true;

    case 'chevronDown':
    case 'expandMore':
      c.drawPath(
        Path()
          ..moveTo(6.8, 9.6)
          ..lineTo(12.0, 14.8)
          ..lineTo(17.2, 9.6),
        s,
      );
      return true;

    case 'chevronUp':
      c.drawPath(
        Path()
          ..moveTo(6.8, 14.4)
          ..lineTo(12.0, 9.2)
          ..lineTo(17.2, 14.4),
        s,
      );
      return true;

    // Minimalist single hollow hexagon nut + tiny center dot (no wavy gear).
    case 'settings':
      final hex = Path();
      for (var i = 0; i < 6; i++) {
        final a = (i * math.pi / 3.0) - math.pi / 6.0;
        final x = 12.0 + 8.4 * math.cos(a);
        final y = 12.0 + 8.4 * math.sin(a);
        if (i == 0) {
          hex.moveTo(x, y);
        } else {
          hex.lineTo(x, y);
        }
      }
      hex.close();
      c.drawPath(hex, s);
      c.drawCircle(const Offset(12.0, 12.0), 1.4, f);
      return true;

    // Single hollow upward triangle outline — bare maximum simplicity.
    case 'send':
      final tri = Path()
        ..moveTo(12.0, 4.8)
        ..lineTo(19.0, 18.2)
        ..lineTo(5.0, 18.2)
        ..close();
      c.drawPath(tri, s);
      return true;

    // Bare hollow square outline.
    case 'stop':
      c.drawRect(const Rect.fromLTWH(7.2, 7.2, 9.6, 9.6), s);
      return true;

    // Crisp compact cross (+).
    case 'add':
      c.drawLine(const Offset(12.0, 6.2), const Offset(12.0, 17.8), s);
      c.drawLine(const Offset(6.2, 12.0), const Offset(17.8, 12.0), s);
      return true;

    // Bare square frame with centered +.
    case 'addCircle':
      c.drawRect(const Rect.fromLTWH(4.5, 4.5, 15.0, 15.0), s);
      c.drawLine(const Offset(12.0, 8.2), const Offset(12.0, 15.8), s);
      c.drawLine(const Offset(8.2, 12.0), const Offset(15.8, 12.0), s);
      return true;

    // Ultra-simple compact diagonal X.
    case 'close':
      c.drawLine(const Offset(7.2, 7.2), const Offset(16.8, 16.8), s);
      c.drawLine(const Offset(16.8, 7.2), const Offset(7.2, 16.8), s);
      return true;

    // Pure minimal circle + detached short slash.
    case 'search':
      c.drawCircle(const Offset(10.6, 10.6), 5.8, s);
      c.drawLine(const Offset(16.2, 16.2), const Offset(19.8, 19.8), s);
      return true;

    // Sharp bracket frame with tiny top-right `+` (no tail, no lines).
    case 'newChat':
      c.drawPath(
        Path()
          ..moveTo(12.0, 5.2)
          ..lineTo(4.6, 5.2)
          ..lineTo(4.6, 19.2)
          ..lineTo(18.6, 19.2)
          ..lineTo(18.6, 12.0),
        s,
      );
      c.drawLine(const Offset(17.6, 3.8), const Offset(17.6, 9.4), s);
      c.drawLine(const Offset(14.8, 6.6), const Offset(20.4, 6.6), s);
      return true;

    // Single vertical hairline divider + 2 minimal ticks.
    case 'sidebarToggle':
      c.drawLine(const Offset(6.6, 4.8), const Offset(6.6, 19.2), s);
      c.drawLine(const Offset(11.4, 9.4), const Offset(19.2, 9.4), s);
      c.drawLine(const Offset(11.4, 14.6), const Offset(17.2, 14.6), s);
      return true;

    // Diagonal slash over crisp baseline.
    case 'edit':
      c.drawLine(const Offset(5.6, 18.8), const Offset(18.8, 18.8), t);
      c.drawLine(const Offset(6.4, 15.6), const Offset(17.2, 4.8), s);
      return true;

    // Two sharp overlapping wireframe squares.
    case 'copy':
      c.drawRect(const Rect.fromLTWH(4.4, 4.4, 10.6, 10.6), t);
      c.drawRect(const Rect.fromLTWH(9.0, 9.0, 10.6, 10.6), s);
      return true;

    // Bare lid bar + crisp rectangular bin.
    case 'delete':
      c.drawLine(const Offset(5.2, 6.8), const Offset(18.8, 6.8), s);
      c.drawRect(const Rect.fromLTWH(7.2, 6.8, 9.6, 12.6), s);
      c.drawLine(const Offset(10.0, 4.4), const Offset(14.0, 4.4), t);
      return true;

    // Minimalist hairline sliders with tiny vertical ticks instead of big circles.
    case 'aiControls':
      c.drawLine(const Offset(4.2, 8.5), const Offset(19.8, 8.5), t);
      c.drawLine(const Offset(14.6, 5.6), const Offset(14.6, 11.4), s);
      c.drawLine(const Offset(4.2, 15.5), const Offset(19.8, 15.5), t);
      c.drawLine(const Offset(9.2, 12.6), const Offset(9.2, 18.4), s);
      return true;

    // Minimal geometric 4-line star cross.
    case 'sparkles':
    case 'wand':
    case 'autoAi':
      c.drawLine(const Offset(12.0, 3.8), const Offset(12.0, 20.2), s);
      c.drawLine(const Offset(3.8, 12.0), const Offset(20.2, 12.0), s);
      c.drawLine(const Offset(7.4, 7.4), const Offset(16.6, 16.6), t);
      c.drawLine(const Offset(16.6, 7.4), const Offset(7.4, 16.6), t);
      return true;

    // 4 crisp dots in a 2×2 grid.
    case 'category':
      for (final o in const [
        Offset(8.0, 8.0),
        Offset(16.0, 8.0),
        Offset(8.0, 16.0),
        Offset(16.0, 16.0),
      ]) {
        c.drawCircle(o, 1.45, f);
      }
      return true;

    // Sharp flat stacked bars.
    case 'layers':
      c.drawLine(const Offset(4.6, 7.4), const Offset(19.4, 7.4), s);
      c.drawLine(const Offset(6.8, 12.0), const Offset(17.2, 12.0), s);
      c.drawLine(const Offset(9.0, 16.6), const Offset(15.0, 16.6), s);
      return true;

    // Pure minimal crosshair globe.
    case 'language':
    case 'webSearch':
      c.drawCircle(const Offset(12.0, 12.0), 8.0, s);
      c.drawLine(const Offset(4.0, 12.0), const Offset(20.0, 12.0), t);
      c.drawLine(const Offset(12.0, 4.0), const Offset(12.0, 20.0), t);
      return true;

    // Crisp minimal L-check.
    case 'check':
      c.drawPath(
        Path()
          ..moveTo(5.6, 12.4)
          ..lineTo(10.0, 16.8)
          ..lineTo(18.6, 7.6),
        s,
      );
      return true;

    case 'checkCircle':
      c.drawRect(const Rect.fromLTWH(4.8, 4.8, 14.4, 14.4), s);
      c.drawPath(
        Path()
          ..moveTo(8.0, 12.2)
          ..lineTo(10.8, 15.0)
          ..lineTo(16.2, 9.2),
        s,
      );
      return true;

    // Sharp rectangle speech box with straight tail.
    case 'chatBubble':
      c.drawPath(
        Path()
          ..moveTo(4.2, 5.4)
          ..lineTo(19.8, 5.4)
          ..lineTo(19.8, 16.2)
          ..lineTo(10.4, 16.2)
          ..lineTo(6.2, 19.6)
          ..lineTo(6.2, 16.2)
          ..lineTo(4.2, 16.2)
          ..close(),
        s,
      );
      return true;

    // Crisp minimal angle brackets `< >` (no slash).
    case 'code':
      c.drawPath(
        Path()
          ..moveTo(9.0, 7.6)
          ..lineTo(4.6, 12.0)
          ..lineTo(9.0, 16.4),
        s,
      );
      c.drawPath(
        Path()
          ..moveTo(15.0, 7.6)
          ..lineTo(19.4, 12.0)
          ..lineTo(15.0, 16.4),
        s,
      );
      return true;

    // Minimal square clock with 2 hairline hands.
    case 'history':
      c.drawRect(const Rect.fromLTWH(4.6, 4.6, 14.8, 14.8), s);
      c.drawLine(const Offset(12.0, 7.8), const Offset(12.0, 12.2), s);
      c.drawLine(const Offset(12.0, 12.2), const Offset(15.8, 14.0), s);
      return true;

    // Minimal diamond swatch outline.
    case 'palette':
      final d = Path()
        ..moveTo(12.0, 4.2)
        ..lineTo(19.8, 12.0)
        ..lineTo(12.0, 19.8)
        ..lineTo(4.2, 12.0)
        ..close();
      c.drawPath(d, s);
      c.drawCircle(const Offset(12.0, 12.0), 1.4, f);
      return true;

    // Two clean stacked rectangles.
    case 'storage':
    case 'database':
      c.drawRect(const Rect.fromLTWH(4.8, 5.2, 14.4, 5.6), s);
      c.drawRect(const Rect.fromLTWH(4.8, 13.2, 14.4, 5.6), s);
      return true;

    // Simple sharp triangle linking 3 vertex dots.
    case 'hub':
      c.drawPath(
        Path()
          ..moveTo(12.0, 5.6)
          ..lineTo(5.6, 17.6)
          ..lineTo(18.4, 17.6)
          ..close(),
        t,
      );
      c.drawCircle(const Offset(12.0, 5.6), 1.45, f);
      c.drawCircle(const Offset(5.6, 17.6), 1.45, f);
      c.drawCircle(const Offset(18.4, 17.6), 1.45, f);
      return true;

    // Sharp key outline (straight square bow + line + single tooth).
    case 'freeKey':
      c.drawRect(const Rect.fromLTWH(4.2, 9.2, 5.8, 5.8), s);
      c.drawLine(const Offset(10.0, 12.0), const Offset(20.0, 12.0), s);
      c.drawLine(const Offset(17.4, 12.0), const Offset(17.4, 15.6), s);
      return true;

    // Sharp horizontal card + single center line.
    case 'paidKey':
      c.drawRect(const Rect.fromLTWH(3.8, 6.6, 16.4, 10.8), s);
      c.drawLine(const Offset(3.8, 10.4), const Offset(20.2, 10.4), t);
      return true;

    // Simple geometric padlock.
    case 'lock':
      c.drawRect(const Rect.fromLTWH(5.8, 10.8, 12.4, 9.0), s);
      c.drawPath(
        Path()
          ..moveTo(8.4, 10.8)
          ..lineTo(8.4, 6.2)
          ..lineTo(15.6, 6.2)
          ..lineTo(15.6, 10.8),
        s,
      );
      return true;

    // Sharp minimalist triangle lightning.
    case 'bolt':
      c.drawPath(
        Path()
          ..moveTo(13.8, 4.0)
          ..lineTo(7.4, 13.0)
          ..lineTo(12.6, 13.0)
          ..lineTo(10.2, 20.0),
        s,
      );
      return true;

    // Bare straight tack pin.
    case 'pin':
      c.drawLine(const Offset(7.4, 5.6), const Offset(16.6, 5.6), s);
      c.drawLine(const Offset(12.0, 5.6), const Offset(12.0, 19.6), s);
      return true;

    case 'pinOff':
      c.drawLine(const Offset(7.4, 5.6), const Offset(16.6, 5.6), s);
      c.drawLine(const Offset(12.0, 5.6), const Offset(12.0, 19.6), s);
      c.drawLine(const Offset(6.0, 18.0), const Offset(18.0, 6.0), t);
      return true;

    default:
      return false;
  }
}

/// Distinct seasonal-themed glyphs for [AppIconPack.seasonal].
///
/// Draws genuinely different shapes tailored to the active real-world season
/// (Winter = ice crystals/snowflakes, Spring = sakura petals/blossoms,
/// Summer = radiant sun orbs/waves, Autumn = maple/leaf motifs).
bool paintSeasonalGlyph(
  String name,
  AlphaPainterCtx p,
  AppSeason season,
) {
  final c = p.canvas;
  final s = p.stroke;
  final t = p.thin;
  final f = p.fill;

  void drawPip(Offset center, double r) {
    switch (season) {
      case AppSeason.winter:
        final d = Path()
          ..moveTo(center.dx, center.dy - r)
          ..lineTo(center.dx + r * 0.85, center.dy)
          ..lineTo(center.dx, center.dy + r)
          ..lineTo(center.dx - r * 0.85, center.dy)
          ..close();
        p.drawSculptedPath(d);
      case AppSeason.spring:
        c.save();
        c.translate(center.dx, center.dy);
        c.rotate(-0.55);
        c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 1.25),
          f,
        );
        c.restore();
      case AppSeason.summer:
        c.drawCircle(center, r * 0.82, s);
        c.drawCircle(center, r * 0.34, f);
      case AppSeason.autumn:
        final leaf = Path()
          ..moveTo(center.dx, center.dy - r * 1.1)
          ..quadraticBezierTo(center.dx + r, center.dy, center.dx, center.dy + r * 1.1)
          ..quadraticBezierTo(center.dx - r, center.dy, center.dx, center.dy - r * 1.1)
          ..close();
        c.save();
        c.translate(center.dx, center.dy);
        c.rotate(0.32);
        c.translate(-center.dx, -center.dy);
        c.drawPath(leaf, f);
        c.restore();
    }
  }

  void drawSeasonEmblem(Offset center, double radius) {
    c.save();
    c.translate(center.dx, center.dy);
    switch (season) {
      case AppSeason.winter:
        // 6-branch ice snowflake.
        for (var i = 0; i < 6; i++) {
          c.rotate(math.pi / 3.0);
          c.drawLine(Offset.zero, Offset(0, -radius), s);
          final b = radius * 0.56;
          c.drawLine(Offset(0, -b), Offset(-radius * 0.28, -b - radius * 0.22), t);
          c.drawLine(Offset(0, -b), Offset(radius * 0.28, -b - radius * 0.22), t);
        }
        c.drawCircle(Offset.zero, radius * 0.16, f);
      case AppSeason.spring:
        // 5-petal sakura blossom.
        for (var i = 0; i < 5; i++) {
          c.save();
          c.rotate((i * math.pi * 2) / 5.0 - math.pi / 2.0);
          c.drawOval(
            Rect.fromCenter(
              center: Offset(0, -radius * 0.52),
              width: radius * 0.58,
              height: radius * 0.84,
            ),
            p.wash,
          );
          c.drawOval(
            Rect.fromCenter(
              center: Offset(0, -radius * 0.52),
              width: radius * 0.58,
              height: radius * 0.84,
            ),
            s,
          );
          c.restore();
        }
        c.drawCircle(Offset.zero, radius * 0.22, f);
      case AppSeason.summer:
        // Radiant sun with alternating long/short rays.
        p.drawSculptedCircle(Offset.zero, radius * 0.44);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4.0;
          final inner = radius * 0.64;
          final outer = i.isEven ? radius : radius * 0.86;
          c.drawLine(
            Offset(math.cos(a) * inner, math.sin(a) * inner),
            Offset(math.cos(a) * outer, math.sin(a) * outer),
            i.isEven ? s : t,
          );
        }
      case AppSeason.autumn:
        // Stylized maple leaf silhouette + stem.
        final maple = Path()
          ..moveTo(0, -radius)
          ..lineTo(radius * 0.24, -radius * 0.36)
          ..lineTo(radius * 0.82, -radius * 0.48)
          ..lineTo(radius * 0.54, radius * 0.08)
          ..lineTo(radius * 0.9, radius * 0.3)
          ..lineTo(radius * 0.26, radius * 0.52)
          ..lineTo(0, radius * 0.44)
          ..lineTo(-radius * 0.26, radius * 0.52)
          ..lineTo(-radius * 0.9, radius * 0.3)
          ..lineTo(-radius * 0.54, radius * 0.08)
          ..lineTo(-radius * 0.82, -radius * 0.48)
          ..lineTo(-radius * 0.24, -radius * 0.36)
          ..close();
        p.drawSculptedPath(maple);
        c.drawLine(Offset(0, radius * 0.4), Offset(0, radius * 0.98), s);
    }
    c.restore();
  }

  switch (name) {
    // 3 seasonal motifs replacing the plain 3 dots!
    case 'more':
      drawPip(const Offset(5.2, 12.0), 2.3);
      drawPip(const Offset(12.0, 12.0), 2.65);
      drawPip(const Offset(18.8, 12.0), 2.3);
      return true;

    // 4 seasonal pips in 2×2 grid.
    case 'category':
      drawPip(const Offset(7.4, 7.4), 2.7);
      drawPip(const Offset(16.6, 7.4), 2.7);
      drawPip(const Offset(7.4, 16.6), 2.7);
      drawPip(const Offset(16.6, 16.6), 2.7);
      return true;

    // Signature seasonal emblem replaces generic stars & sparkles.
    case 'sparkles':
    case 'wand':
    case 'autoAi':
      drawSeasonEmblem(const Offset(12.0, 12.0), 8.2);
      return true;

    // Settings becomes the full seasonal rosette/emblem hub!
    case 'settings':
      drawSeasonEmblem(const Offset(12.0, 12.0), 8.4);
      c.drawCircle(const Offset(12.0, 12.0), 2.2, p.wash);
      return true;

    // Seasonal menu bars (waves for summer, pip-tipped bars for winter/spring/autumn).
    case 'menu':
      if (season == AppSeason.summer) {
        for (final y in const [7.2, 12.0, 16.8]) {
          final wave = Path()
            ..moveTo(4.0, y)
            ..quadraticBezierTo(8.0, y - 2.0, 12.0, y)
            ..quadraticBezierTo(16.0, y + 2.0, 20.0, y);
          c.drawPath(wave, s);
        }
      } else {
        c.drawLine(const Offset(4.2, 7.2), const Offset(17.0, 7.2), s);
        c.drawLine(const Offset(4.2, 12.0), const Offset(14.2, 12.0), s);
        c.drawLine(const Offset(4.2, 16.8), const Offset(16.8, 16.8), s);
        drawPip(const Offset(19.6, 7.2), 1.7);
        drawPip(const Offset(17.4, 12.0), 1.55);
        drawPip(const Offset(19.4, 16.8), 1.7);
      }
      return true;

    // Scalloped/curved seasonal cross.
    case 'add':
      c.drawLine(const Offset(12.0, 4.6), const Offset(12.0, 19.4), s);
      c.drawLine(const Offset(4.6, 12.0), const Offset(19.4, 12.0), s);
      drawPip(const Offset(12.0, 12.0), 2.5);
      return true;

    case 'addCircle':
      p.drawSculptedCircle(const Offset(12.0, 12.0), 8.2);
      c.drawLine(const Offset(12.0, 7.8), const Offset(12.0, 16.2), s);
      c.drawLine(const Offset(7.8, 12.0), const Offset(16.2, 12.0), s);
      drawPip(const Offset(19.0, 5.2), 2.0);
      return true;

    // Seasonal kite/paper-dart send icon with trailing seasonal pip.
    case 'send':
      final dart = Path()
        ..moveTo(12.0, 3.6)
        ..quadraticBezierTo(15.2, 10.6, 19.4, 15.8)
        ..quadraticBezierTo(14.6, 13.8, 12.0, 16.2)
        ..quadraticBezierTo(9.4, 13.8, 4.6, 15.8)
        ..quadraticBezierTo(8.8, 10.6, 12.0, 3.6)
        ..close();
      p.drawSculptedPath(dart);
      drawPip(const Offset(12.0, 19.6), 1.9);
      return true;

    // Soft rotated diamond / seasonal tile for stop.
    case 'stop':
      final tile = Path()
        ..moveTo(12.0, 4.6)
        ..quadraticBezierTo(16.8, 6.2, 19.4, 12.0)
        ..quadraticBezierTo(16.8, 17.8, 12.0, 19.4)
        ..quadraticBezierTo(7.2, 17.8, 4.6, 12.0)
        ..quadraticBezierTo(7.2, 6.2, 12.0, 4.6)
        ..close();
      p.drawSculptedPath(tile);
      return true;

    // Crossed seasonal branches with center motif.
    case 'close':
      c.drawLine(const Offset(6.2, 6.2), const Offset(17.8, 17.8), s);
      c.drawLine(const Offset(17.8, 6.2), const Offset(6.2, 17.8), s);
      drawPip(const Offset(12.0, 12.0), 2.1);
      return true;

    // Soft rounded cloud-like bubble + tiny seasonal motif.
    case 'newChat':
      final bubble = Path()
        ..moveTo(12.0, 4.6)
        ..cubicTo(17.4, 4.6, 20.4, 7.6, 20.4, 11.8)
        ..cubicTo(20.4, 15.8, 17.4, 18.6, 12.4, 18.6)
        ..lineTo(8.6, 18.6)
        ..lineTo(4.6, 20.6)
        ..lineTo(6.0, 16.4)
        ..cubicTo(4.2, 15.0, 3.6, 13.4, 3.6, 11.8)
        ..cubicTo(3.6, 7.6, 6.6, 4.6, 12.0, 4.6)
        ..close();
      p.drawSculptedPath(bubble);
      drawPip(const Offset(12.0, 11.6), 2.4);
      return true;

    // Seasonal sliders with themed pips as knobs.
    case 'aiControls':
      c.drawLine(const Offset(4.0, 8.2), const Offset(20.0, 8.2), t);
      c.drawLine(const Offset(4.0, 15.8), const Offset(20.0, 15.8), t);
      drawPip(const Offset(15.2, 8.2), 3.0);
      drawPip(const Offset(8.8, 15.8), 3.0);
      return true;

    // Seasonal decorative back arrow with pip accent.
    case 'back':
      c.drawPath(
        Path()
          ..moveTo(13.6, 6.0)
          ..quadraticBezierTo(9.0, 10.0, 5.2, 12.0)
          ..quadraticBezierTo(9.0, 14.0, 13.6, 18.0),
        s,
      );
      c.drawLine(const Offset(6.2, 12.0), const Offset(16.6, 12.0), t);
      drawPip(const Offset(19.0, 12.0), 1.85);
      return true;

    // Ornate palette cluster of 3 seasonal pips.
    case 'palette':
      drawPip(const Offset(8.4, 9.6), 3.4);
      drawPip(const Offset(15.8, 9.2), 3.2);
      drawPip(const Offset(12.2, 16.4), 3.6);
      return true;

    default:
      return false;
  }
}
