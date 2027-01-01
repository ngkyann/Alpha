import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Four-season visual theme & icon identity, strictly locked to the real-world
/// current season on the user's device.
enum AppSeason {
  spring,
  summer,
  autumn,
  winter;

  /// Resolves the active astronomical/meteorological season from [now] (or today).
  static AppSeason current([DateTime? now]) {
    final month = (now ?? DateTime.now()).month;
    return switch (month) {
      >= 3 && <= 5 => AppSeason.spring,
      >= 6 && <= 8 => AppSeason.summer,
      >= 9 && <= 11 => AppSeason.autumn,
      _ => AppSeason.winter,
    };
  }

  String label({required bool isVi}) => switch (this) {
    AppSeason.spring => isVi ? 'Mùa xuân' : 'Spring',
    AppSeason.summer => isVi ? 'Mùa hạ' : 'Summer',
    AppSeason.autumn => isVi ? 'Mùa thu' : 'Autumn',
    AppSeason.winter => isVi ? 'Mùa đông' : 'Winter',
  };

  Color get accentColor => switch (this) {
    AppSeason.spring => const Color(0xFFE11D74),
    AppSeason.summer => const Color(0xFF0284C7),
    AppSeason.autumn => const Color(0xFFF97316),
    AppSeason.winter => const Color(0xFF60A5FA),
  };

  AppColorPalette get palette => switch (this) {
    // Each season uses 1 cohesive main base family + 1 seasonal accent.
    AppSeason.spring => const AppColorPalette(
      brightness: Brightness.light,
      background: Color(0xFFFCF7F9),
      surface: Color(0xFFFFFFFF),
      surfaceVariant: Color(0xFFF6ECF1),
      foreground: Color(0xFF2B1B22),
      muted: Color(0xFF7D636E),
      outline: Color(0xFFEAD7E0),
      primary: Color(0xFFE11D74),
      codeBackground: Color(0xFFF7EEF2),
      success: Color(0xFF16A34A),
      warning: Color(0xFFD97706),
      info: Color(0xFFE11D74),
    ),
    AppSeason.summer => const AppColorPalette(
      brightness: Brightness.light,
      background: Color(0xFFF4FAFC),
      surface: Color(0xFFFFFFFF),
      surfaceVariant: Color(0xFFE6F3F7),
      foreground: Color(0xFF112A33),
      muted: Color(0xFF51727E),
      outline: Color(0xFFCEE3EA),
      primary: Color(0xFF0284C7),
      codeBackground: Color(0xFFEAF4F8),
      success: Color(0xFF16A34A),
      warning: Color(0xFFD97706),
      info: Color(0xFF0284C7),
    ),
    AppSeason.autumn => const AppColorPalette(
      brightness: Brightness.dark,
      background: Color(0xFF18120F),
      surface: Color(0xFF231B16),
      surfaceVariant: Color(0xFF2E241E),
      foreground: Color(0xFFF5ECE6),
      muted: Color(0xFFB59B8C),
      outline: Color(0xFF42332A),
      primary: Color(0xFFF97316),
      codeBackground: Color(0xFF1D1612),
      success: Color(0xFF4ADE80),
      warning: Color(0xFFFBBF24),
      info: Color(0xFFF97316),
    ),
    AppSeason.winter => const AppColorPalette(
      brightness: Brightness.dark,
      background: Color(0xFF0C1420),
      surface: Color(0xFF131E2E),
      surfaceVariant: Color(0xFF1A283D),
      foreground: Color(0xFFEBF3FC),
      muted: Color(0xFF8EA5BF),
      outline: Color(0xFF2A3C54),
      primary: Color(0xFF60A5FA),
      codeBackground: Color(0xFF0F1826),
      success: Color(0xFF34D399),
      warning: Color(0xFFFBBF24),
      info: Color(0xFF60A5FA),
    ),
  };
}
