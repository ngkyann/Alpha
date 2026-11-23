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

  // Khởi tạo ThemeData một lần, tránh tạo lại khi rebuild.
  late final ThemeData lightTheme = _buildLightTheme();
  late final ThemeData darkTheme = _buildDarkTheme();
  late final ThemeData grayTheme = _buildGrayTheme();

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
    // Cập nhật giao diện ngay lập tức.
    themeMode.value = mode;

    // Lưu lựa chọn để giữ lại sau khi khởi động ứng dụng.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.appThemeMode, mode.name);
  }

  ThemeData _buildLightTheme() {
    const background = Color(0xFFFFFFFF);
    const surface = Color(0xFFF6F7F9);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF7655C9),
        brightness: Brightness.light,
        surface: surface,
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(backgroundColor: background, elevation: 0),
    );
  }

  ThemeData _buildDarkTheme() {
    const background = Color(0xFF101010);
    const surface = Color(0xFF1E1E1E);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFB99AFF),
        brightness: Brightness.dark,
        surface: surface,
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(backgroundColor: background, elevation: 0),
    );
  }

  ThemeData _buildGrayTheme() {
    const background = Color(0xFF1F2023);
    const surface = Color(0xFF2A2B30);
    const codeBackground = Color(0xFF32343A);
    const foreground = Color(0xFFECECEC);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,

      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFA99AD6),
        onPrimary: Color(0xFF1F2023),
        secondary: Color(0xFFA99AD6),
        onSecondary: Color(0xFF1F2023),
        surface: surface,
        onSurface: foreground,
        error: Color(0xFFFF6B6B),
        onError: Color(0xFF1F2023),
      ),

      scaffoldBackgroundColor: background,

      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),

      cardTheme: const CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),

      drawerTheme: const DrawerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),

      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: TextStyle(color: Color(0xFF92949B)),
        border: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xFFA99AD6), width: 1),
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),

      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: foreground),
        bodyMedium: TextStyle(color: foreground),
        bodySmall: TextStyle(color: foreground),
        titleLarge: TextStyle(color: foreground),
        titleMedium: TextStyle(color: foreground),
        titleSmall: TextStyle(color: foreground),
        labelLarge: TextStyle(color: foreground),
        labelMedium: TextStyle(color: foreground),
        labelSmall: TextStyle(color: foreground),
      ),

      dividerTheme: const DividerThemeData(
        color: Color(0xFF3A3B40),
        thickness: 1,
      ),

      iconTheme: const IconThemeData(color: foreground),

      // Màu dành cho các widget code nếu chúng sử dụng colorScheme.
      extensions: const <ThemeExtension<dynamic>>[
        CodeBlockTheme(background: codeBackground, foreground: foreground),
      ],
    );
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
