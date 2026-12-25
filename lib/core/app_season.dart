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
    AppSeason.spring => const Color(0xFFD64579),
    AppSeason.summer => const Color(0xFF0891B2),
    AppSeason.autumn => const Color(0xFFE68A3E),
    AppSeason.winter => const Color(0xFF7CC4FA),
  };

  AppColorPalette get palette => switch (this) {
    AppSeason.spring => const AppColorPalette(
      brightness: Brightness.light,
      background: Color(0xFFFBF7F9),
      surface: Color(0xFFFFFFFF),
      surfaceVariant: Color(0xFFF5EAF0),
      foreground: Color(0xFF2B1D24),
      muted: Color(0xFF7E6671),
      outline: Color(0xFFE6D4DD),
      primary: Color(0xFFD64579),
      codeBackground: Color(0xFFF3E7ED),
      success: Color(0xFF2D9B66),
      warning: Color(0xFFCB8318),
      info: Color(0xFF4284D6),
    ),
    AppSeason.summer => const AppColorPalette(
      brightness: Brightness.light,
      background: Color(0xFFF2F9FB),
      surface: Color(0xFFFFFFFF),
      surfaceVariant: Color(0xFFE3F2F6),
      foreground: Color(0xFF102A33),
      muted: Color(0xFF537582),
      outline: Color(0xFFCDE3EA),
      primary: Color(0xFF0891B2),
      codeBackground: Color(0xFFE5F2F6),
      success: Color(0xFF1F9D6F),
      warning: Color(0xFFD98A1A),
      info: Color(0xFF0284C7),
    ),
    AppSeason.autumn => const AppColorPalette(
      brightness: Brightness.dark,
      background: Color(0xFF17110E),
      surface: Color(0xFF221A15),
      surfaceVariant: Color(0xFF2D231D),
      foreground: Color(0xFFF6ECE4),
      muted: Color(0xFFB79F8E),
      outline: Color(0xFF403128),
      primary: Color(0xFFE68A3E),
      codeBackground: Color(0xFF1D1612),
      success: Color(0xFF52B788),
      warning: Color(0xFFF4A261),
      info: Color(0xFF74B3CE),
    ),
    AppSeason.winter => const AppColorPalette(
      brightness: Brightness.dark,
      background: Color(0xFF0B111C),
      surface: Color(0xFF121B2B),
      surfaceVariant: Color(0xFF1A2538),
      foreground: Color(0xFFE8F2FC),
      muted: Color(0xFF8EA5BF),
      outline: Color(0xFF26354C),
      primary: Color(0xFF7CC4FA),
      codeBackground: Color(0xFF0F1726),
      success: Color(0xFF4CC38A),
      warning: Color(0xFFF5B85C),
      info: Color(0xFF63B3ED),
    ),
  };
}
