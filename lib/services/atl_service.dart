import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';

class AtlService {
  static const int maxVersionBytes = 128;
  static const int maxRulesBytes = 1024 * 1024; // 1 MB

  final http.Client _httpClient;
  final bool _ownsHttpClient;

  AtlService({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client(),
      _ownsHttpClient = httpClient == null;

  void _emitStatus(ValueChanged<String>? callback, String message) {
    try {
      callback?.call(message);
    } catch (error, stackTrace) {
      debugPrint('ATL status callback failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  /// Strips unexpected ASCII control characters while keeping tabs/newlines.
  static String sanitizeRulesText(String raw) {
    return raw.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '');
  }

  /// Verifies optional SHA-256 hex digest (case-insensitive) for downloaded rules.
  static bool verifyRulesChecksum(String rulesContent, String expectedSha256) {
    final normalized = expectedSha256.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    final actual = sha256.convert(utf8.encode(rulesContent)).toString();
    return actual == normalized;
  }

  /// Lấy phiên bản và rules đang lưu trong máy.
  Future<Map<String, String?>> getLocalAtl() async {
    final prefs = await SharedPreferences.getInstance();

    return {
      'version': prefs.getString(PreferenceKeys.atlVersion),
      'rules': prefs.getString(PreferenceKeys.atlRules),
    };
  }

  /// Kiểm tra và tải bản cập nhật từ GitHub.
  ///
  /// Trả về:
  /// - true: Có bản mới và cập nhật thành công.
  /// - false: Đã mới nhất hoặc xảy ra lỗi.
  Future<bool> checkAndDownload({
    ValueChanged<String>? onStatus,
    String? expectedSha256,
  }) async {
    try {
      _emitStatus(onStatus, 'Đang kiểm tra phiên bản ATL...');

      // 1. Tải phiên bản từ GitHub.
      final versionRes = await _httpClient
          .get(Uri.parse(AtlConstants.versionUrl))
          .timeout(AtlConstants.requestTimeout);

      if (versionRes.statusCode != 200) {
        throw Exception(
          'Không thể tải Version (HTTP ${versionRes.statusCode})',
        );
      }

      if (versionRes.bodyBytes.length > maxVersionBytes) {
        throw Exception('Dữ liệu phiên bản ATL vượt giới hạn an toàn.');
      }

      final remoteVersion = sanitizeRulesText(versionRes.body).trim();

      if (remoteVersion.isEmpty) {
        throw Exception('Phiên bản ATL tải về không hợp lệ.');
      }

      // 2. So sánh với phiên bản đang lưu.
      final prefs = await SharedPreferences.getInstance();
      final localVersion = prefs.getString(PreferenceKeys.atlVersion);

      if (localVersion == remoteVersion) {
        _emitStatus(onStatus, 'ATL đã là bản mới nhất ($remoteVersion)');
        return false;
      }

      // 3. Tải bộ quy tắc mới.
      _emitStatus(onStatus, 'Đang tải bộ quy tắc ATL $remoteVersion...');

      final rulesRes = await _httpClient
          .get(Uri.parse(AtlConstants.rulesUrl))
          .timeout(AtlConstants.requestTimeout);

      if (rulesRes.statusCode != 200) {
        throw Exception('Không thể tải RULES.md (HTTP ${rulesRes.statusCode})');
      }

      if (rulesRes.bodyBytes.length > maxRulesBytes) {
        throw Exception(
          'Bộ quy tắc ATL vượt giới hạn kích thước (${maxRulesBytes ~/ 1024} KB).',
        );
      }

      if (expectedSha256 != null &&
          !verifyRulesChecksum(rulesRes.body, expectedSha256)) {
        throw Exception('Mã kiểm tra SHA-256 của RULES.md không khớp.');
      }

      final remoteRules = sanitizeRulesText(rulesRes.body);

      if (remoteRules.trim().isEmpty) {
        throw Exception('Bộ quy tắc ATL tải về bị trống.');
      }

      // 4. Keep the previous rules so they can be restored if saving the
      // new version marker fails. SharedPreferences does not provide a txn.
      final previousRules = prefs.getString(PreferenceKeys.atlRules);
      final savedRules = await prefs.setString(
        PreferenceKeys.atlRules,
        remoteRules,
      );

      if (!savedRules) {
        throw Exception('Không thể lưu RULES.md.');
      }

      final savedVersion = await prefs.setString(
        PreferenceKeys.atlVersion,
        remoteVersion,
      );

      if (!savedVersion) {
        if (previousRules == null) {
          await prefs.remove(PreferenceKeys.atlRules);
        } else {
          await prefs.setString(PreferenceKeys.atlRules, previousRules);
        }
        throw Exception('Không thể lưu phiên bản ATL.');
      }

      _emitStatus(onStatus, 'Cập nhật ATL thành công!');

      return true;
    } catch (e, stackTrace) {
      debugPrint('Lỗi cập nhật ATL: $e');
      debugPrintStack(stackTrace: stackTrace);

      _emitStatus(onStatus, 'Lỗi cập nhật ATL: $e');

      return false;
    }
  }

  /// Đóng HTTP client khi không còn sử dụng service.
  void dispose() {
    if (_ownsHttpClient) _httpClient.close();
  }
}
