import 'package:flutter/foundation.dart';

/// Single source of truth for Alpha's version across all platforms.
/// Reads compile-time `--dart-define=APP_VERSION` / `APP_BUILD_NUMBER` values
/// (avoiding bundling `pubspec.yaml` as a runtime asset).
class AppVersion {
  AppVersion._();

  static const String _defaultVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '2.0.1',
  );
  static const String _defaultBuildNumber = String.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: '8',
  );

  static String _version = _defaultVersion;
  static String _buildNumber = _defaultBuildNumber;
  static bool _loaded = false;

  static String get version => _version;
  static String get buildNumber => _buildNumber;
  static String get display => 'v$_version';
  static bool get isLoaded => _loaded;

  /// Parses `version: X.Y.Z+build` (or `version: X.Y.Z`) from raw `pubspec.yaml` text.
  static ({String version, String buildNumber}) parseFromPubspec(
    String pubspecContent,
  ) {
    final match = RegExp(
      r'^version:\s*([^\s#]+)',
      multiLine: true,
    ).firstMatch(pubspecContent);
    if (match == null) {
      throw const FormatException('Missing version field in pubspec.yaml');
    }
    final raw = match.group(1)!.trim();
    final plusIndex = raw.indexOf('+');
    if (plusIndex < 0) {
      return (version: raw, buildNumber: '0');
    }
    final base = raw.substring(0, plusIndex).trim();
    final build = raw.substring(plusIndex + 1).trim();
    return (
      version: base.isEmpty ? '0.0.0' : base,
      buildNumber: build.isEmpty ? '0' : build,
    );
  }

  /// Loads `version` and `buildNumber` from [overrideContent] (when supplied,
  /// e.g. in tests) or from compile-time `APP_VERSION` / `APP_BUILD_NUMBER`.
  static Future<void> loadFromPubspec({String? overrideContent}) async {
    try {
      if (overrideContent != null) {
        final parsed = parseFromPubspec(overrideContent);
        _version = parsed.version;
        _buildNumber = parsed.buildNumber;
      } else {
        _version = _defaultVersion;
        _buildNumber = _defaultBuildNumber;
      }
      _loaded = true;
    } catch (e, stackTrace) {
      debugPrint('[AppVersion] Failed to load version metadata: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
}
