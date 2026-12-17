import 'dart:io' show Platform;

/// Native IO platform capability queries without leaking dart:io into UI code.
abstract final class PlatformInfo {
  static bool get isWeb => false;
  static bool get isWindows => Platform.isWindows;
  static bool get isLinux => Platform.isLinux;
  static bool get isMacOS => Platform.isMacOS;
  static bool get isAndroid => Platform.isAndroid;
  static bool get isIOS => Platform.isIOS;
  static bool get isDesktopFfiDatabase =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  static bool get supportsLocalAi => true;
  static String get pathSeparator => Platform.pathSeparator;
}
