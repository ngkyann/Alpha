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

  static const light = AppColorPalette(
    brightness: Brightness.light,
    background: Color(0xFFF7F7FB),
    surface: Colors.white,
    surfaceVariant: Color(0xFFF0EFF6),
    primary: Color(0xFF398FE5),
    foreground: Color(0xFF24212D),
    muted: Color(0xFF777382),
    outline: Color(0xFFE7E3EE),
    codeBackground: Color(0xFFF1F0F5),
    success: Color(0xFF1F9D6B),
    warning: Color(0xFFD9822B),
    info: Color(0xFF398FE5),
  );

  static const dark = AppColorPalette(
    brightness: Brightness.dark,
    background: Color(0xFF15151A),
    surface: Color(0xFF202027),
    surfaceVariant: Color(0xFF292832),
    primary: Color(0xFFE8EEFA),
    foreground: Color(0xFFF1EFF6),
    muted: Color(0xFFAAA6B4),
    outline: Color(0xFF393743),
    codeBackground: Color(0xFF19191F),
    success: Color(0xFF4CD69E),
    warning: Color(0xFFF4B266),
    info: Color(0xFF7BB8FF),
  );

  static const gray = AppColorPalette(
    brightness: Brightness.dark,
    background: Color(0xFF202126),
    surface: Color(0xFF292B31),
    surfaceVariant: Color(0xFF32343B),
    primary: Color(0xFFAFA0DF),
    foreground: Color(0xFFECECF0),
    muted: Color(0xFFA4A5AE),
    outline: Color(0xFF41434B),
    codeBackground: Color(0xFF22242A),
    success: Color(0xFF5CD4A5),
    warning: Color(0xFFE9AF6B),
    info: Color(0xFFAFA0DF),
  );
}
