import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AtlService {
  // Link raw GitHub của bạn
  static const _versionUrl =
      'https://raw.githubusercontent.com/ngkyann/ATL/main/Version';
  static const _rulesUrl =
      'https://raw.githubusercontent.com/ngkyann/ATL/main/Defines/RULES.md';

  static const _keyAtVersion = 'atl_version';
  static const _keyAtRules = 'atl_rules';

  /// Lấy phiên bản và rules đang lưu trong máy
  Future<Map<String, String?>> getLocalAtl() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'version': prefs.getString(_keyAtVersion),
      'rules': prefs.getString(_keyAtRules),
    };
  }

  /// Kiểm tra và tải bản cập nhật từ GitHub
  /// Trả về `true` nếu có bản mới, `false` nếu đã là mới nhất hoặc lỗi.
  Future<bool> checkAndDownload({Function(String status)? onStatus}) async {
    try {
      onStatus?.call('Đang kiểm tra phiên bản ATL...');

      // 1. Tải Version
      final versionRes = await http.get(Uri.parse(_versionUrl));
      if (versionRes.statusCode != 200)
        throw Exception('Không thể tải Version');
      final remoteVersion = versionRes.body.trim();

      // 2. So sánh với bản Local
      final prefs = await SharedPreferences.getInstance();
      final localVersion = prefs.getString(_keyAtVersion);

      if (localVersion == remoteVersion) {
        onStatus?.call('ATL đã là bản mới nhất ($remoteVersion)');
        return false;
      }

      // 3. Nếu có bản mới, tải RULES.md
      onStatus?.call('Đang tải bộ quy tắc ATL $remoteVersion...');
      final rulesRes = await http.get(Uri.parse(_rulesUrl));
      if (rulesRes.statusCode != 200) throw Exception('Không thể tải RULES.md');
      final remoteRules = rulesRes.body;

      // 4. Lưu vào máy
      await prefs.setString(_keyAtVersion, remoteVersion);
      await prefs.setString(_keyAtRules, remoteRules);

      onStatus?.call('Cập nhật ATL thành công!');
      return true;
    } catch (e) {
      debugPrint('Lỗi ATL: $e');
      onStatus?.call('Lỗi cập nhật ATL: $e');
      return false;
    }
  }
}
