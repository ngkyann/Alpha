import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'constants.dart';
import 'app_colors.dart';

enum AppThemeMode { system, light, dark, gray }

class ThemeManager {
  static final ThemeManager _instance = ThemeManager._internal();

  factory ThemeManager() => _instance;

  ThemeManager._internal();

  final ValueNotifier<AppThemeMode> themeMode = ValueNotifier<AppThemeMode>(
    AppThemeMode.system,
  );
  final ValueNotifier<double> fontScale = ValueNotifier<double>(1.0);

  late final ThemeData lightTheme = _buildTheme(AppColors.light);
  late final ThemeData darkTheme = _buildTheme(AppColors.dark);
  late final ThemeData grayTheme = _buildTheme(AppColors.gray);

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedTheme = prefs.getString(PreferenceKeys.appThemeMode);
      if (savedTheme != null) {
        themeMode.value = AppThemeMode.values.firstWhere(
          (mode) => mode.name == savedTheme,
          orElse: () => AppThemeMode.system,
        );
      }
      final savedScale = prefs.getDouble(PreferenceKeys.appFontScale);
      if (savedScale != null && savedScale >= 0.85 && savedScale <= 1.25) {
        fontScale.value = savedScale;
      }
    } catch (error, stackTrace) {
      debugPrint('Failed to load saved theme: $error');
      debugPrintStack(stackTrace: stackTrace);

      themeMode.value = AppThemeMode.system;
    }
  }

  Future<void> setTheme(AppThemeMode mode) async {
    if (themeMode.value == mode) return;

    final prefs = await SharedPreferences.getInstance();

    // Persist before updating the UI.
    await prefs.setString(PreferenceKeys.appThemeMode, mode.name);

    themeMode.value = mode;
  }

  Future<void> setFontScale(double scale) async {
    final clamped = scale.clamp(0.85, 1.25);
    if ((fontScale.value - clamped).abs() < 0.001) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(PreferenceKeys.appFontScale, clamped);
    fontScale.value = clamped;
  }

  ThemeData _buildTheme(AppColorPalette palette) {
    final isDark = palette.brightness == Brightness.dark;

    // Generate all Material 3 tonal roles from the selected palette. This is
    // important: primaryContainer/secondaryContainer must not fall back to
    // Material's default purple when the app switches themes.
    final generatedScheme = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: palette.brightness,
    );
    final scheme = generatedScheme.copyWith(
      primary: palette.primary,
      onPrimary: isDark ? const Color(0xFF202126) : Colors.white,
      secondary: palette.primary,
      onSecondary: isDark ? const Color(0xFF202126) : Colors.white,
      surface: palette.surface,
      onSurface: palette.foreground,
      surfaceDim: palette.background,
      surfaceBright: palette.surface,
      surfaceContainerLowest: palette.background,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surface,
      surfaceContainerHigh: palette.surfaceVariant,
      surfaceContainerHighest: palette.surfaceVariant,
      onSurfaceVariant: palette.muted,
      outline: palette.outline,
      outlineVariant: palette.outline,
      error: const Color(0xFFE45B67),
      onError: Colors.white,
      shadow: Colors.black.withValues(alpha: isDark ? 0.18 : 0.06),
      scrim: Colors.black54,
      inverseSurface: palette.foreground,
      onInverseSurface: palette.background,
      inversePrimary: palette.primary,
    );
    final background = palette.background;
    final surface = palette.surface;
    final surfaceVariant = palette.surfaceVariant;
    final foreground = palette.foreground;
    final muted = palette.muted;
    final outline = palette.outline;
    final primary = palette.primary;
    final codeBackground = palette.codeBackground;

    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: surface,
      dividerColor: outline,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: foreground,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: foreground),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: outline.withValues(alpha: 0.75)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceVariant,
        hintStyle: TextStyle(color: muted, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: foreground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        elevation: 8,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: outline.withValues(alpha: 0.8)),
        ),
        menuPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surface,
        elevation: 8,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: outline.withValues(alpha: 0.7)),
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      dividerTheme: DividerThemeData(color: outline, thickness: 1),
      textTheme: Typography.material2021().black
          .apply(bodyColor: foreground, displayColor: foreground)
          .copyWith(bodySmall: TextStyle(color: muted, fontSize: 12)),
      extensions: <ThemeExtension<dynamic>>[
        CodeBlockTheme(background: codeBackground, foreground: foreground),
        AppStatusColors(
          success: palette.success,
          warning: palette.warning,
          info: palette.info,
        ),
      ],
    );
  }

  ThemeMode getMaterialThemeMode(AppThemeMode mode) {
    return switch (mode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark || AppThemeMode.gray => ThemeMode.dark,
    };
  }

  ThemeData getTheme(
    AppThemeMode mode, {
    Brightness platformBrightness = Brightness.dark,
  }) {
    switch (mode) {
      case AppThemeMode.system:
        return platformBrightness == Brightness.light ? lightTheme : darkTheme;
      case AppThemeMode.light:
        return lightTheme;
      case AppThemeMode.dark:
        return darkTheme;
      case AppThemeMode.gray:
        return grayTheme;
    }
  }
}

@immutable
class CodeBlockTheme extends ThemeExtension<CodeBlockTheme> {
  final Color background;
  final Color foreground;

  const CodeBlockTheme({required this.background, required this.foreground});

  @override
  CodeBlockTheme copyWith({Color? background, Color? foreground}) {
    return CodeBlockTheme(
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
    );
  }

  @override
  CodeBlockTheme lerp(
    covariant ThemeExtension<CodeBlockTheme>? other,
    double t,
  ) {
    if (other is! CodeBlockTheme) return this;
    return CodeBlockTheme(
      background: Color.lerp(background, other.background, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
    );
  }
}

@immutable
class AppStatusColors extends ThemeExtension<AppStatusColors> {
  final Color success;
  final Color warning;
  final Color info;

  const AppStatusColors({
    required this.success,
    required this.warning,
    required this.info,
  });

  @override
  AppStatusColors copyWith({Color? success, Color? warning, Color? info}) {
    return AppStatusColors(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      info: info ?? this.info,
    );
  }

  @override
  AppStatusColors lerp(
    covariant ThemeExtension<AppStatusColors>? other,
    double t,
  ) {
    if (other is! AppStatusColors) return this;
    return AppStatusColors(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}
