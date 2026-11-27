import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../services/settings_service.dart';

class LocaleManager {
  LocaleManager._();

  static final LocaleManager _instance = LocaleManager._();

  factory LocaleManager() => _instance;

  static const supportedLocales = [Locale('en'), Locale('vi')];

  final SettingsService _settings = SettingsService();

  final ValueNotifier<Locale> locale = ValueNotifier(const Locale('en'));

  Future<void>? _initFuture;

  Future<void> init() {
    return _initFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      final saved = await _settings.getLocale();

      if (saved != null) {
        locale.value = _localeFromCode(saved);
        return;
      }
    } catch (error, stackTrace) {
      debugPrint('Failed to load saved locale: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    locale.value = _deviceLocale();
  }

  Locale _deviceLocale() {
    final code = PlatformDispatcher.instance.locale.languageCode;
    return _localeFromCode(code);
  }

  Locale _localeFromCode(String code) {
    return Locale(code.toLowerCase() == 'vi' ? 'vi' : 'en');
  }

  Future<void> setLocale(Locale value) async {
    final nextLocale = _localeFromCode(value.languageCode);

    if (locale.value == nextLocale) return;

    // Save first so the UI and persisted preference stay consistent.
    await _settings.saveLocale(nextLocale.languageCode);

    locale.value = nextLocale;
  }
}
