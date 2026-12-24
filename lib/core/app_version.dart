import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Single source of truth for Alpha's version, read directly from the bundled
/// `pubspec.yaml` asset at startup so bumping `version:` in `pubspec.yaml`
/// automatically updates the app everywhere across all platforms.
class AppVersion {
  AppVersion._();

  static String _version = '0.0.0';
  static String _buildNumber = '0';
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

  /// Loads `version` and `buildNumber` from the bundled `pubspec.yaml` asset.
  static Future<void> loadFromPubspec({String? overrideContent}) async {
    try {
      final raw =
          overrideContent ?? await rootBundle.loadString('pubspec.yaml');
      final parsed = parseFromPubspec(raw);
      _version = parsed.version;
      _buildNumber = parsed.buildNumber;
      _loaded = true;
    } catch (e, stackTrace) {
      debugPrint('[AppVersion] Failed to read pubspec.yaml: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
}
