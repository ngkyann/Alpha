import 'dart:io';

import 'package:alpha/app.dart';
import 'package:alpha/core/app_version.dart';
import 'package:alpha/core/constants.dart';
import 'package:alpha/core/locale_manager.dart';
import 'package:alpha/core/theme_manager.dart';
import 'package:alpha/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  testWidgets('Alpha renders theme modes and switches locales cleanly', (
    tester,
  ) async {
    final themeManager = ThemeManager();
    final localeManager = LocaleManager();

    await themeManager.setTheme(AppThemeMode.dark);
    await localeManager.setLocale(const Locale('en'));

    await tester.pumpWidget(
      Alpha(
        home: Builder(
          builder: (context) => Scaffold(
            body: Text(AppLocalizations.of(context).settings),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Settings'))).brightness,
      Brightness.dark,
    );

    await themeManager.setTheme(AppThemeMode.light);
    await localeManager.setLocale(const Locale('vi'));
    await tester.pumpAndSettle();

    expect(find.text('Cài đặt'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Cài đặt'))).brightness,
      Brightness.light,
    );

    await themeManager.setTheme(AppThemeMode.gray);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Cài đặt'))).brightness,
      Brightness.dark,
    );
  });

  test('AppVersion loads dynamically from pubspec.yaml and matches AppConstants', () async {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final expected = AppVersion.parseFromPubspec(pubspec);

    await AppVersion.loadFromPubspec();

    expect(AppVersion.isLoaded, isTrue);
    expect(AppVersion.version, expected.version);
    expect(AppVersion.buildNumber, expected.buildNumber);
    expect(AppVersion.display, 'v${expected.version}');
    expect(AppConstants.appVersion, expected.version);
  });
}
