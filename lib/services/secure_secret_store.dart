import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Encrypted secret storage backed by OS keychains (`flutter_secure_storage`:
/// Android Keystore, iOS/macOS Keychain, Windows DPAPI/Credential Manager,
/// Linux libsecret). On Web it uses Web Crypto + localStorage; browser XSS risk
/// remains a platform limitation for client-side BYOK apps.
///
/// Automatically migrates legacy plaintext entries from `SharedPreferences`
/// and deletes the plaintext copy ONLY when persistence into the real secure
/// store succeeds (never when falling back to volatile in-memory RAM).
class SecureSecretStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static final Map<String, String> _testFallbackMemory = <String, String>{};
  static bool _forceFallback = false;

  SecureSecretStore._();

  @visibleForTesting
  static void enableMemoryFallbackForTest({bool enabled = true}) {
    _forceFallback = enabled;
    if (!enabled) _testFallbackMemory.clear();
  }

  @visibleForTesting
  static void resetFallbackForTest() {
    _testFallbackMemory.clear();
  }

  static Future<String?> read(String key) async {
    if (_forceFallback) {
      return _testFallbackMemory[key];
    }
    try {
      final stored = await _storage.read(key: key);
      if (stored != null) return stored;
      return _testFallbackMemory[key];
    } on MissingPluginException {
      return _testFallbackMemory[key];
    } on UnsupportedError {
      return _testFallbackMemory[key];
    } on PlatformException catch (error) {
      debugPrint('[SecureSecretStore] read failed for "$key": $error');
      return _testFallbackMemory[key];
    }
  }

  /// Writes [key] -> [value]. Returns `true` if persisted to the underlying
  /// secure store (or explicit test fallback), or `false` if forced to fall
  /// back to volatile RAM unexpectedly.
  static Future<bool> write(String key, String value) async {
    if (_forceFallback) {
      _testFallbackMemory[key] = value;
      return true;
    }
    try {
      await _storage.write(key: key, value: value);
      _testFallbackMemory.remove(key);
      return true;
    } on MissingPluginException {
      _testFallbackMemory[key] = value;
      debugPrint(
        '[SecureSecretStore] plugin unavailable; keeping "$key" in RAM only.',
      );
      return false;
    } on UnsupportedError {
      _testFallbackMemory[key] = value;
      debugPrint(
        '[SecureSecretStore] unsupported environment; keeping "$key" in RAM only.',
      );
      return false;
    } on PlatformException catch (error) {
      _testFallbackMemory[key] = value;
      debugPrint('[SecureSecretStore] write failed for "$key": $error');
      return false;
    }
  }

  static Future<void> delete(String key) async {
    if (_forceFallback) {
      _testFallbackMemory.remove(key);
      return;
    }
    try {
      await _storage.delete(key: key);
    } on MissingPluginException {
      _testFallbackMemory.remove(key);
    } on UnsupportedError {
      _testFallbackMemory.remove(key);
    } on PlatformException catch (error) {
      debugPrint('[SecureSecretStore] delete failed for "$key": $error');
    }
    _testFallbackMemory.remove(key);
  }

  /// Reads [key] from encrypted storage; if absent, checks legacy plaintext
  /// `SharedPreferences`, migrates it into encrypted storage, and removes the
  /// plaintext entry ONLY if persistent migration succeeded.
  static Future<String?> readWithLegacyMigration(
    String key, {
    SharedPreferences? prefs,
  }) async {
    final encrypted = await read(key);
    if (encrypted != null && encrypted.isNotEmpty) {
      return encrypted;
    }
    final store = prefs ?? await SharedPreferences.getInstance();
    final legacy = store.getString(key);
    if (legacy != null && legacy.isNotEmpty) {
      final persisted = await write(key, legacy);
      if (persisted) {
        await store.remove(key);
      }
      return legacy;
    }
    return null;
  }
}
