import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'screens/chat_screen.dart';
import 'services/local_ai_service.dart';
import 'core/theme_manager.dart';

final LocalAiService localAi = LocalAiService();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await ThemeManager().init();

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  runApp(const AlphaApp());
}

class AlphaApp extends StatelessWidget {
  const AlphaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeManager = ThemeManager();

    return ValueListenableBuilder<AppThemeMode>(
      valueListenable: themeManager.themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'Alpha_AI',
          debugShowCheckedModeBanner: false,
          theme: themeManager.lightTheme,
          darkTheme: mode == AppThemeMode.gray
              ? themeManager.grayTheme
              : themeManager.darkTheme,
          themeMode:
              mode == AppThemeMode.light ? ThemeMode.light : ThemeMode.dark,
          home: const ChatScreen(),
        );
      },
    );
  }
}
