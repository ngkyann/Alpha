import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/alpha_motion.dart';
import 'app_colors.dart';
import 'app_season.dart';
import 'constants.dart';

enum AppThemeMode { system, light, dark, gray, seasonal }

/// Selectable app-wide icon pack styles.
enum AppIconPack { defaultFlutter, alpha, minimal, seasonal }

/// Architectural shape/elevation tokens giving each [AppThemeMode] an
/// unmistakably distinct visual identity beyond palette swaps.
@immutable
class ThemeVisualStyle {
  final double cardRadius;
  final double inputRadius;
  final double buttonRadius;
  final double dialogRadius;
  final double sheetRadius;
  final double borderWidth;
  final double cardElevation;
  final double titleLetterSpacing;
  final double iconBtnRadius;

  const ThemeVisualStyle({
    required this.cardRadius,
    required this.inputRadius,
    required this.buttonRadius,
    required this.dialogRadius,
    required this.sheetRadius,
    required this.borderWidth,
    required this.cardElevation,
    required this.titleLetterSpacing,
    required this.iconBtnRadius,
  });

  /// Crisp Editorial Daylight (Light)
  static const light = ThemeVisualStyle(
    cardRadius: 12,
    inputRadius: 10,
    buttonRadius: 10,
    dialogRadius: 16,
    sheetRadius: 20,
    borderWidth: 1.0,
    cardElevation: 1.5,
    titleLetterSpacing: -0.35,
    iconBtnRadius: 10,
  );

  /// Obsidian Cyber Neon (Dark) — sleek futuristic curves & pill buttons
  static const dark = ThemeVisualStyle(
    cardRadius: 22,
    inputRadius: 20,
    buttonRadius: 999,
    dialogRadius: 28,
    sheetRadius: 30,
    borderWidth: 1.0,
    cardElevation: 0.0,
    titleLetterSpacing: -0.1,
    iconBtnRadius: 999,
  );

  /// Industrial Architectural Blueprint (Gray) — sharp 4px corners & thick steel rims
  static const gray = ThemeVisualStyle(
    cardRadius: 4,
    inputRadius: 4,
    buttonRadius: 4,
    dialogRadius: 8,
    sheetRadius: 10,
    borderWidth: 1.5,
    cardElevation: 0.0,
    titleLetterSpacing: 0.25,
    iconBtnRadius: 4,
  );

  /// Artisanal Soft Seasonal — plush organic curves & tinted accent frames
  static const seasonal = ThemeVisualStyle(
    cardRadius: 26,
    inputRadius: 22,
    buttonRadius: 24,
    dialogRadius: 30,
    sheetRadius: 32,
    borderWidth: 1.25,
    cardElevation: 0.5,
    titleLetterSpacing: -0.2,
    iconBtnRadius: 16,
  );

  static ThemeVisualStyle forMode(AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => light,
    AppThemeMode.dark => dark,
    AppThemeMode.gray => gray,
    AppThemeMode.seasonal => seasonal,
    AppThemeMode.system => dark,
  };
}

class ThemeManager {
  static const double minFontScale = 0.75;
  static const double maxFontScale = 1.25;
  static const double smallFontScale = 0.82;
  static const double standardFontScale = 0.90;
  static const double largeFontScale = 1.06;

  static final ThemeManager _instance = ThemeManager._internal();

  factory ThemeManager() => _instance;

  ThemeManager._internal();

  final ValueNotifier<AppThemeMode> themeMode = ValueNotifier<AppThemeMode>(
    AppThemeMode.system,
  );
  /// Ephemeral in-memory preview shown while swiping the theme carousel.
  /// Never persisted until [setTheme] is called.
  final ValueNotifier<AppThemeMode?> previewThemeMode =
      ValueNotifier<AppThemeMode?>(null);
  final ValueNotifier<double> fontScale = ValueNotifier<double>(
    standardFontScale,
  );
  final ValueNotifier<AppIconPack> iconPack = ValueNotifier<AppIconPack>(
    AppIconPack.alpha,
  );
  final ValueNotifier<bool> seasonalEffectsEnabled = ValueNotifier<bool>(false);

  AppThemeMode get effectiveThemeMode =>
      previewThemeMode.value ?? themeMode.value;

  void setPreviewTheme(AppThemeMode? mode) {
    if (previewThemeMode.value == mode) return;
    previewThemeMode.value = mode;
  }

  void clearPreviewTheme() {
    if (previewThemeMode.value == null) return;
    previewThemeMode.value = null;
  }

  late final ThemeData lightTheme = _buildTheme(
    AppColors.light,
    style: ThemeVisualStyle.light,
  );
  late final ThemeData darkTheme = _buildTheme(
    AppColors.dark,
    style: ThemeVisualStyle.dark,
  );
  late final ThemeData grayTheme = _buildTheme(
    AppColors.gray,
    style: ThemeVisualStyle.gray,
  );
  late final Map<AppSeason, ThemeData> _seasonalThemes = {
    for (final s in AppSeason.values)
      s: _buildTheme(s.palette, style: ThemeVisualStyle.seasonal),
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
      if (savedScale != null &&
          savedScale >= minFontScale &&
          savedScale <= maxFontScale) {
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
    previewThemeMode.value = null;
    if (themeMode.value == mode) return;

    final prefs = await SharedPreferences.getInstance();

    // Persist before updating the UI.
    await prefs.setString(PreferenceKeys.appThemeMode, mode.name);

    themeMode.value = mode;
  }

  Future<void> setFontScale(double scale) async {
    if (!scale.isFinite) return;
    final clamped = scale.clamp(minFontScale, maxFontScale);
    if ((fontScale.value - clamped).abs() < 0.001) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(PreferenceKeys.appFontScale, clamped);
    fontScale.value = clamped;
  }

  ThemeData _buildTheme(
    AppColorPalette palette, {
    required ThemeVisualStyle style,
  }) {
    final isDark = palette.brightness == Brightness.dark;

    // Generate all Material 3 tonal roles from the selected palette. This is
    // important: primaryContainer/secondaryContainer must not fall back to
    // Material's default purple when the app switches themes.
    final generatedScheme = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: palette.brightness,
    );
    final onPrimary = isDark ? const Color(0xFF101216) : Colors.white;
    final primaryTint = Color.alphaBlend(
      palette.primary.withValues(alpha: isDark ? 0.22 : 0.14),
      palette.surface,
    );
    final scheme = generatedScheme.copyWith(
      primary: palette.primary,
      onPrimary: onPrimary,
      primaryContainer: primaryTint,
      onPrimaryContainer: palette.foreground,
      secondary: palette.primary,
      onSecondary: onPrimary,
      secondaryContainer: primaryTint,
      onSecondaryContainer: palette.foreground,
      tertiary: palette.primary,
      onTertiary: onPrimary,
      tertiaryContainer: primaryTint,
      onTertiaryContainer: palette.foreground,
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
      shadow: Colors.black.withValues(alpha: isDark ? 0.24 : 0.08),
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
          TargetPlatform.android: AlphaSlidePageTransitionsBuilder(),
          TargetPlatform.iOS: AlphaSlidePageTransitionsBuilder(),
          TargetPlatform.macOS: AlphaSlidePageTransitionsBuilder(),
          TargetPlatform.windows: AlphaSlidePageTransitionsBuilder(),
          TargetPlatform.linux: AlphaSlidePageTransitionsBuilder(),
          TargetPlatform.fuchsia: AlphaSlidePageTransitionsBuilder(),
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
          letterSpacing: style.titleLetterSpacing,
        ),
        iconTheme: IconThemeData(color: foreground),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: style.cardElevation,
        margin: EdgeInsets.zero,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(style.cardRadius),
          side: BorderSide(
            color: outline.withValues(alpha: style.borderWidth > 1.2 ? 0.95 : 0.8),
            width: style.borderWidth,
          ),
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
          borderRadius: BorderRadius.circular(style.inputRadius),
          borderSide: BorderSide(color: outline, width: style.borderWidth),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(style.inputRadius),
          borderSide: BorderSide(color: outline, width: style.borderWidth),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(style.inputRadius),
          borderSide: BorderSide(color: primary, width: style.borderWidth + 0.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(style.buttonRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(color: outline, width: style.borderWidth),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(style.buttonRadius),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: foreground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(style.iconBtnRadius),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        elevation: style.cardElevation > 0 ? 8 : 4,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(style.cardRadius),
          side: BorderSide(color: outline, width: style.borderWidth),
        ),
        menuPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surface,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(style.sheetRadius),
          ),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(style.dialogRadius),
          side: BorderSide(color: outline, width: style.borderWidth),
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(style.cardRadius),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(style.cardRadius),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: outline,
        thickness: style.borderWidth > 1.2 ? 1.2 : 1.0,
      ),
      textTheme: (() {
        final t = Typography.material2021().black.apply(
          bodyColor: foreground,
          displayColor: foreground,
        );
        return t.copyWith(
          titleSmall: (t.titleSmall ?? const TextStyle()).copyWith(
            letterSpacing: style.titleLetterSpacing * 0.5,
          ),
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
