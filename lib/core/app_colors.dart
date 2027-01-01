import 'package:flutter/material.dart';

/// Central source of truth for Alpha's theme palettes.
///
/// Change the values here to adjust the appearance of the entire application.
/// Semantic roles such as primaryContainer and secondaryContainer are derived
/// from [primary] by Material 3's tonal palette generation.
@immutable
class AppColorPalette {
  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color primary;
  final Color foreground;
  final Color muted;
  final Color outline;
  final Color codeBackground;
  final Color success;
  final Color warning;
  final Color info;

  const AppColorPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.primary,
    required this.foreground,
    required this.muted,
    required this.outline,
    required this.codeBackground,
    required this.success,
    required this.warning,
    required this.info,
  });
}

abstract final class AppColors {
  static const List<String> monoFontFallback = [
    'JetBrains Mono',
    'Cascadia Code',
    'SF Mono',
    'Roboto Mono',
    'Consolas',
    'monospace',
  ];

  /// Light — 1 main color (crisp white/off-white) + 1 accent (Royal Blue).
  static const light = AppColorPalette(
    brightness: Brightness.light,
    background: Color(0xFFF6F7F9),
    surface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFFECEFF3),
    primary: Color(0xFF2563EB),
    foreground: Color(0xFF14181F),
    muted: Color(0xFF647082),
    outline: Color(0xFFD8DEE6),
    codeBackground: Color(0xFFEEF1F5),
    success: Color(0xFF16A34A),
    warning: Color(0xFFD97706),
    info: Color(0xFF2563EB),
  );

  /// Dark — 1 main color (deep obsidian black) + 1 accent (Electric Cyan).
  static const dark = AppColorPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0A0A0D),
    surface: Color(0xFF131418),
    surfaceVariant: Color(0xFF1B1D24),
    primary: Color(0xFF38BDF8),
    foreground: Color(0xFFEDF2F7),
    muted: Color(0xFF8C97A8),
    outline: Color(0xFF262A33),
    codeBackground: Color(0xFF0D0E12),
    success: Color(0xFF22C55E),
    warning: Color(0xFFEAB308),
    info: Color(0xFF38BDF8),
  );

  /// Gray — 1 main color (neutral graphite gray) + 1 accent (cool Silver Slate).
  static const gray = AppColorPalette(
    brightness: Brightness.dark,
    background: Color(0xFF26282B),
    surface: Color(0xFF303337),
    surfaceVariant: Color(0xFF3A3E43),
    primary: Color(0xFF9CA3AF),
    foreground: Color(0xFFF1F3F5),
    muted: Color(0xFFA7AEB8),
    outline: Color(0xFF4C5157),
    codeBackground: Color(0xFF222427),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    info: Color(0xFF9CA3AF),
  );
}
