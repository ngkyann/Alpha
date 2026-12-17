/// Fallback stub platform capability queries.
abstract final class PlatformInfo {
  static bool get isWeb => false;
  static bool get isWindows => false;
  static bool get isLinux => false;
  static bool get isMacOS => false;
  static bool get isAndroid => false;
  static bool get isIOS => false;
  static bool get isDesktopFfiDatabase => false;
  static bool get supportsLocalAi => false;
  static String get pathSeparator => '/';
}
