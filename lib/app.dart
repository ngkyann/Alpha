import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/constants.dart';
import 'core/locale_manager.dart';
import 'core/theme_manager.dart';
import 'l10n/app_localizations.dart';
import 'screens/chat/chat_screen.dart';
import 'services/app_command_palette.dart';
import 'services/floating_bubble_controller.dart';
import 'services/keyboard_shortcuts_service.dart';
import 'widgets/command_palette_dialog.dart';
import 'widgets/floating_chat_bubble.dart';
import 'widgets/seasonal_ambient_overlay.dart';

/// Root application widget configuring theme, localization, global keyboard
/// handling (`Ctrl + K` Command Palette & prioritized `Esc`), and entry screen.
class Alpha extends StatefulWidget {
  final Widget? home;

  const Alpha({super.key, this.home});

  @override
  State<Alpha> createState() => _AlphaState();
}

class _AlphaState extends State<Alpha> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _shortcutsService = KeyboardShortcutsService();
  Map<String, String> _shortcuts = KeyboardShortcutsService.defaultMap();
  int _shortcutLoadSeq = 0;

  @override
  void initState() {
    super.initState();
    CommandPaletteController.instance.attachHost(
      navigatorKey: _navigatorKey,
      presenter: showCommandPaletteDialog,
    );
    _loadShortcuts();
    FloatingBubbleController.instance.syncFromSettings();
    AppSettingsEvents.revision.addListener(_syncBubbleFromSettings);
    KeyboardShortcutsService.revision.addListener(_loadShortcuts);
    HardwareKeyboard.instance.addHandler(_handleRootHardwareKey);
  }

  void _syncBubbleFromSettings() {
    if (!mounted) return;
    FloatingBubbleController.instance.syncFromSettings();
  }

  Future<void> _loadShortcuts() async {
    final seq = ++_shortcutLoadSeq;
    final loaded = await _shortcutsService.load();
    if (mounted && seq == _shortcutLoadSeq) {
      _shortcuts = loaded;
    }
  }

  bool _handleRootHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    if (ShortcutCaptureGuard.isCapturing) return false;

    final paletteKey = _shortcuts['palette'] ?? 'Ctrl + K';
    if (KeyboardShortcutsService.eventMatches(paletteKey, event)) {
      CommandPaletteController.instance.toggle();
      return true;
    }

    if (KeyboardShortcutsService.isUnmodifiedEscape(event)) {
      final nav = _navigatorKey.currentState;
      if (nav == null) return false;

      // FloatingChatBubble sits in an Overlay above the Navigator, so collapse
      // an expanded mini bubble before popping routes underneath it.
      if (FloatingBubbleController.instance.state ==
          BubbleVisualState.expanded) {
        FloatingBubbleController.instance.collapse();
        return true;
      }

      // Always prioritize closing the Command Palette, any pushed page/dialog,
      // or an inline embedded workspace pane.
      if (nav.canPop()) {
        nav.maybePop();
        return true;
      }

      final delegate = CommandPaletteController.instance.chatDelegate;
      if (delegate?.closeEmbeddedView?.call() == true) {
        return true;
      }

      // Only toggle the sidebar when directly on the root chat screen and
      // the sidebar shortcut is configured to Esc.
      if ((_shortcuts['sidebar'] ?? 'Esc').toLowerCase() == 'esc') {
        if (delegate != null) {
          delegate.toggleSidebar();
          return true;
        }
      }
    }

    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleRootHardwareKey);
    AppSettingsEvents.revision.removeListener(_syncBubbleFromSettings);
    KeyboardShortcutsService.revision.removeListener(_loadShortcuts);
    CommandPaletteController.instance.detachHost(_navigatorKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = ThemeManager();
    final localeManager = LocaleManager();
    return ValueListenableBuilder<AppThemeMode>(
      valueListenable: themeManager.themeMode,
      builder: (context, savedMode, _) => ValueListenableBuilder<AppThemeMode?>(
        valueListenable: themeManager.previewThemeMode,
        builder: (context, previewMode, _) {
          final mode = previewMode ?? savedMode;
          return ValueListenableBuilder<double>(
            valueListenable: themeManager.fontScale,
            builder: (context, scale, _) => ValueListenableBuilder<Locale>(
              valueListenable: localeManager.locale,
              builder: (context, locale, _) => MaterialApp(
                navigatorKey: _navigatorKey,
                title: AppConstants.appName,
                debugShowCheckedModeBanner: false,
                themeMode: themeManager.getMaterialThemeMode(mode),
                theme: mode == AppThemeMode.gray
                    ? themeManager.grayTheme
                    : mode == AppThemeMode.seasonal
                    ? themeManager.getTheme(AppThemeMode.seasonal)
                    : themeManager.lightTheme,
                darkTheme: mode == AppThemeMode.gray
                    ? themeManager.grayTheme
                    : mode == AppThemeMode.seasonal
                    ? themeManager.getTheme(AppThemeMode.seasonal)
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
                    child: Stack(
                      children: [
                        SeasonalAmbientOverlay(child: child),
                        Positioned.fill(
                          child: Overlay(
                            initialEntries: [
                              OverlayEntry(
                                builder: (_) => FloatingChatBubble(
                                  controller: FloatingBubbleController.instance,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
                home: widget.home ?? const ChatScreen(),
              ),
            ),
          );
        },
      ),
    );
  }
}
