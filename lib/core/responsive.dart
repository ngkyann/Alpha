import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';

/// Three-tier responsive viewport classification across mobile, tablet, and desktop/web.
enum AppScreenSize { compact, medium, expanded }

abstract final class AppBreakpoints {
  static const double compactMax = 600;
  static const double mediumMax = 1024;
  static const double readingMaxWidth = 1080;
  static const double settingsMaxWidth = 820;
  static const double sidebarWidth = 292;
  static const double sidebarRailWidth = 60;

  static AppScreenSize ofWidth(double width) {
    if (width < compactMax) return AppScreenSize.compact;
    if (width < mediumMax) return AppScreenSize.medium;
    return AppScreenSize.expanded;
  }

  static AppScreenSize of(BuildContext context) {
    return ofWidth(MediaQuery.sizeOf(context).width);
  }

  static bool isCompact(BuildContext context) =>
      of(context) == AppScreenSize.compact;

  static bool isExpanded(BuildContext context) =>
      of(context) == AppScreenSize.expanded;

  /// True for Windows, Linux, macOS, and desktop-class Web viewports.
  static bool supportsDesktopShortcuts(BuildContext context) {
    if (kIsWeb) return MediaQuery.sizeOf(context).width >= compactMax;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  static bool get isNativeDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static bool get isTouchMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
}
