import 'package:flutter/material.dart';

import 'core/constants.dart';
import 'core/locale_manager.dart';
import 'core/theme_manager.dart';
import 'l10n/app_localizations.dart';
import 'screens/chat/chat_screen.dart';

/// Root application widget configuring theme, localization, and entry screen.
class Alpha extends StatelessWidget {
  final Widget? home;

  const Alpha({super.key, this.home});

  @override
  Widget build(BuildContext context) {
    final themeManager = ThemeManager();
    final localeManager = LocaleManager();
    return ValueListenableBuilder<AppThemeMode>(
      valueListenable: themeManager.themeMode,
      builder: (context, mode, _) => ValueListenableBuilder<double>(
        valueListenable: themeManager.fontScale,
        builder: (context, scale, _) => ValueListenableBuilder<Locale>(
          valueListenable: localeManager.locale,
          builder: (context, locale, _) => MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            themeMode: themeManager.getMaterialThemeMode(mode),
            theme: mode == AppThemeMode.gray
                ? themeManager.grayTheme
                : themeManager.lightTheme,
            darkTheme: mode == AppThemeMode.gray
                ? themeManager.grayTheme
                : themeManager.darkTheme,
            themeAnimationDuration: const Duration(milliseconds: 350),
            themeAnimationCurve: Curves.easeInOut,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: TextScaler.linear(scale),
                ),
                child: child,
              );
            },
            home: home ?? const ChatScreen(),
          ),
        ),
      ),
    );
  }
}
