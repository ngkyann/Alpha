import 'package:alpha/core/theme_manager.dart';
import 'package:alpha/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sets up clean mock preferences and encrypted storage, and wraps a widget
/// with Alpha's theme and l10n.
Future<void> resetTestPreferences([Map<String, Object>? values]) async {
  SharedPreferences.setMockInitialValues(values ?? <String, Object>{});
  FlutterSecureStorage.setMockInitialValues(<String, String>{});
}

Widget buildTestApp({
  required Widget child,
  Locale locale = const Locale('en'),
  AppThemeMode themeMode = AppThemeMode.dark,
}) {
  return MaterialApp(
    theme: ThemeManager().getTheme(themeMode),
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: child),
  );
}
