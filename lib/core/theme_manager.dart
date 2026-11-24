import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'constants.dart';

enum AppThemeMode { light, dark, gray }

class ThemeManager {
  static final ThemeManager _instance = ThemeManager._internal();

  factory ThemeManager() => _instance;

  ThemeManager._internal();

  final ValueNotifier<AppThemeMode> themeMode = ValueNotifier<AppThemeMode>(
    AppThemeMode.dark,
  );

  late final ThemeData lightTheme = _buildTheme(
    brightness: Brightness.light,
    background: const Color(0xFFF7F7FB),
    surface: Colors.white,
    surfaceVariant: const Color(0xFFF0EFF6),
    primary: const Color(0xFF7655C9),
    foreground: const Color(0xFF24212D),
    muted: const Color(0xFF777382),
    outline: const Color(0xFFE7E3EE),
    codeBackground: const Color(0xFFF1F0F5),
  );

  late final ThemeData darkTheme = _buildTheme(
    brightness: Brightness.dark,
    background: const Color(0xFF15151A),
    surface: const Color(0xFF202027),
    surfaceVariant: const Color(0xFF292832),
    primary: const Color(0xFFB99AFF),
    foreground: const Color(0xFFF1EFF6),
    muted: const Color(0xFFAAA6B4),
    outline: const Color(0xFF393743),
    codeBackground: const Color(0xFF19191F),
  );

  late final ThemeData grayTheme = _buildTheme(
    brightness: Brightness.dark,
    background: const Color(0xFF202126),
    surface: const Color(0xFF292B31),
    surfaceVariant: const Color(0xFF32343B),
    primary: const Color(0xFFAFA0DF),
    foreground: const Color(0xFFECECF0),
    muted: const Color(0xFFA4A5AE),
    outline: const Color(0xFF41434B),
    codeBackground: const Color(0xFF22242A),
  );

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTheme = prefs.getString(PreferenceKeys.appThemeMode);
    if (savedTheme == null) return;

    themeMode.value = AppThemeMode.values.firstWhere(
      (mode) => mode.name == savedTheme,
      orElse: () => AppThemeMode.dark,
    );
  }

  Future<void> setTheme(AppThemeMode mode) async {
    themeMode.value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.appThemeMode, mode.name);
  }

  ThemeData _buildTheme({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color surfaceVariant,
    required Color primary,
    required Color foreground,
    required Color muted,
    required Color outline,
    required Color codeBackground,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: isDark ? const Color(0xFF241B35) : Colors.white,
      secondary: primary,
      onSecondary: isDark ? const Color(0xFF241B35) : Colors.white,
      error: const Color(0xFFE45B67),
      onError: Colors.white,
      surface: surface,
      onSurface: foreground,
      surfaceContainerHighest: surfaceVariant,
      onSurfaceVariant: muted,
      outline: outline,
      outlineVariant: outline,
      shadow: Colors.black.withOpacity(isDark ? 0.18 : 0.06),
      scrim: Colors.black54,
      inverseSurface: foreground,
      onInverseSurface: background,
      inversePrimary: primary,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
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
          side: BorderSide(color: outline.withOpacity(0.75)),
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
      dividerTheme: DividerThemeData(color: outline, thickness: 1),
      textTheme: Typography.material2021().black
          .apply(bodyColor: foreground, displayColor: foreground)
          .copyWith(bodySmall: TextStyle(color: muted, fontSize: 12)),
      extensions: <ThemeExtension<dynamic>>[
        CodeBlockTheme(background: codeBackground, foreground: foreground),
      ],
    );

    return base;
  }

  ThemeData getTheme(AppThemeMode mode) {
    switch (mode) {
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
