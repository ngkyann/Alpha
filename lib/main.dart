import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'l10n/app_localizations.dart';
import 'core/locale_manager.dart';
import 'screens/chat/chat_screen.dart';
import 'core/constants.dart';
import 'core/theme_manager.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  await ThemeManager().init();
  await LocaleManager().init();
  runApp(const Alpha());
}

class Alpha extends StatelessWidget {
  const Alpha({super.key});
  @override
  Widget build(BuildContext context) {
    final themeManager = ThemeManager();
    final localeManager = LocaleManager();
    return ValueListenableBuilder<AppThemeMode>(
      valueListenable: themeManager.themeMode,
      builder: (context, mode, _) => ValueListenableBuilder<Locale>(
        valueListenable: localeManager.locale,
        builder: (context, locale, _) => MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: themeManager.getTheme(mode),
          themeAnimationDuration: const Duration(milliseconds: 350),
          themeAnimationCurve: Curves.easeInOut,
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const ChatScreen(),
        ),
      ),
    );
  }
}
