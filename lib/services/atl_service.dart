import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';

class AtlService {
  final http.Client _httpClient;

  AtlService({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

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
  Future<bool> checkAndDownload({ValueChanged<String>? onStatus}) async {
    try {
      onStatus?.call('Đang kiểm tra phiên bản ATL...');

      // 1. Tải phiên bản từ GitHub.
      final versionRes = await _httpClient
          .get(Uri.parse(AtlConstants.versionUrl))
          .timeout(AtlConstants.requestTimeout);

      if (versionRes.statusCode != 200) {
        throw Exception(
          'Không thể tải Version (HTTP ${versionRes.statusCode})',
        );
      }

      final remoteVersion = versionRes.body.trim();

      if (remoteVersion.isEmpty) {
        throw Exception('Phiên bản ATL tải về không hợp lệ.');
      }

      // 2. So sánh với phiên bản đang lưu.
      final prefs = await SharedPreferences.getInstance();
      final localVersion = prefs.getString(PreferenceKeys.atlVersion);

      if (localVersion == remoteVersion) {
        onStatus?.call('ATL đã là bản mới nhất ($remoteVersion)');
        return false;
      }

      // 3. Tải bộ quy tắc mới.
      onStatus?.call('Đang tải bộ quy tắc ATL $remoteVersion...');

      final rulesRes = await _httpClient
          .get(Uri.parse(AtlConstants.rulesUrl))
          .timeout(AtlConstants.requestTimeout);

      if (rulesRes.statusCode != 200) {
        throw Exception('Không thể tải RULES.md (HTTP ${rulesRes.statusCode})');
      }

      final remoteRules = rulesRes.body;

      if (remoteRules.trim().isEmpty) {
        throw Exception('Bộ quy tắc ATL tải về bị trống.');
      }

      // 4. Chỉ lưu sau khi cả hai nội dung đã hợp lệ.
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
        throw Exception('Không thể lưu phiên bản ATL.');
      }

      onStatus?.call('Cập nhật ATL thành công!');

      return true;
    } catch (e, stackTrace) {
      debugPrint('Lỗi cập nhật ATL: $e');
      debugPrintStack(stackTrace: stackTrace);

      onStatus?.call('Lỗi cập nhật ATL: $e');

      return false;
    }
  }

  /// Đóng HTTP client khi không còn sử dụng service.
  void dispose() {
    _httpClient.close();
  }
}
