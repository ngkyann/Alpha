import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'app.dart';
import 'core/app_version.dart';
import 'core/locale_manager.dart';
import 'core/theme_manager.dart';
import 'platform/platform_info.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (PlatformInfo.isWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  } else if (PlatformInfo.isDesktopFfiDatabase) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  await AppVersion.loadFromPubspec();
  await ThemeManager().init();
  await LocaleManager().init();
  runApp(const Alpha());
}
