import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';
import 'app_season.dart';
import 'constants.dart';

enum AppThemeMode { system, light, dark, gray, seasonal }

/// Selectable app-wide icon pack styles.
enum AppIconPack { defaultFlutter, alpha, minimal, seasonal }

class ThemeManager {
  static final ThemeManager _instance = ThemeManager._internal();

  factory ThemeManager() => _instance;

  ThemeManager._internal();

  final ValueNotifier<AppThemeMode> themeMode = ValueNotifier<AppThemeMode>(
    AppThemeMode.system,
  );
  final ValueNotifier<double> fontScale = ValueNotifier<double>(1.0);
  final ValueNotifier<AppIconPack> iconPack = ValueNotifier<AppIconPack>(
    AppIconPack.alpha,
  );
  final ValueNotifier<bool> seasonalEffectsEnabled = ValueNotifier<bool>(false);

  late final ThemeData lightTheme = _buildTheme(AppColors.light);
  late final ThemeData darkTheme = _buildTheme(AppColors.dark);
  late final ThemeData grayTheme = _buildTheme(AppColors.gray);
  late final Map<AppSeason, ThemeData> _seasonalThemes = {
    for (final s in AppSeason.values) s: _buildTheme(s.palette),
  };

  /// Active real-world season (users may only use the current season's theme/icons).
  AppSeason activeSeason([DateTime? now]) => AppSeason.current(now);

  Future<void>? _initFuture;

  Future<void> init() => _initFuture ??= _initInternal();

  Future<void> _initInternal() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final savedTheme = prefs.getString(PreferenceKeys.appThemeMode);
      if (savedTheme != null) {
        themeMode.value = AppThemeMode.values.firstWhere(
          (mode) => mode.name == savedTheme,
          orElse: () => AppThemeMode.system,
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Failed to load saved theme: $error');
      debugPrintStack(stackTrace: stackTrace);
      themeMode.value = AppThemeMode.system;
    }
    try {
      final savedScale = prefs.getDouble(PreferenceKeys.appFontScale);
      if (savedScale != null && savedScale >= 0.85 && savedScale <= 1.25) {
        fontScale.value = savedScale;
      }
    } catch (error) {
      debugPrint('Failed to load saved font scale: $error');
    }
    try {
      final savedPack = prefs.getString(PreferenceKeys.appIconPack);
      if (savedPack != null) {
        iconPack.value = AppIconPack.values.firstWhere(
          (pack) => pack.name == savedPack,
          orElse: () => AppIconPack.alpha,
        );
      }
    } catch (error) {
      debugPrint('Failed to load saved icon pack: $error');
    }
    try {
      seasonalEffectsEnabled.value =
          prefs.getBool(PreferenceKeys.seasonalEffectsEnabled) ?? false;
    } catch (error) {
      debugPrint('Failed to load seasonal effects flag: $error');
    }
  }

  Future<void> setIconPack(AppIconPack pack) async {
    if (iconPack.value == pack) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.appIconPack, pack.name);
    iconPack.value = pack;
  }

  Future<void> setSeasonalEffectsEnabled(bool enabled) async {
    if (seasonalEffectsEnabled.value == enabled) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.seasonalEffectsEnabled, enabled);
    seasonalEffectsEnabled.value = enabled;
  }

  Future<void> setTheme(AppThemeMode mode) async {
    if (themeMode.value == mode) return;

    final prefs = await SharedPreferences.getInstance();

    // Persist before updating the UI.
    await prefs.setString(PreferenceKeys.appThemeMode, mode.name);

    themeMode.value = mode;
  }

  Future<void> setFontScale(double scale) async {
    if (!scale.isFinite) return;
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
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
          TargetPlatform.fuchsia: CupertinoPageTransitionsBuilder(),
        },
      ),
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
      textTheme: (() {
        final t = Typography.material2021().black.apply(
          bodyColor: foreground,
          displayColor: foreground,
        );
        return t.copyWith(
          bodySmall: (t.bodySmall ?? const TextStyle()).copyWith(
            color: muted,
            fontSize: 12,
          ),
        );
      })(),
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
      AppThemeMode.seasonal =>
        activeSeason().palette.brightness == Brightness.light
            ? ThemeMode.light
            : ThemeMode.dark,
    };
  }

  ThemeData getTheme(
    AppThemeMode mode, {
    Brightness platformBrightness = Brightness.dark,
    DateTime? nowOverride,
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
      case AppThemeMode.seasonal:
        return _seasonalThemes[activeSeason(nowOverride)]!;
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
