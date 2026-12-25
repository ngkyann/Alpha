import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiServerLogEntry {
  final DateTime timestamp;
  final String method;
  final String path;
  final int statusCode;
  final String detail;
  final int latencyMs;

  const ApiServerLogEntry({
    required this.timestamp,
    required this.method,
    required this.path,
    required this.statusCode,
    required this.detail,
    this.latencyMs = 0,
  });

  bool get isError => statusCode >= 400;
}

String? normalizeAllowedOrigin(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed == '*' || trimmed.contains('*')) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  if (uri.hasQuery || uri.hasFragment || uri.userInfo.isNotEmpty) return null;
  if (uri.path.isNotEmpty && uri.path != '/') return null;
  final host = uri.host.toLowerCase();
  final needsPort =
      uri.hasPort &&
      !((scheme == 'http' && uri.port == 80) ||
          (scheme == 'https' && uri.port == 443));
  final formattedHost = host.contains(':') ? '[$host]' : host;
  return needsPort
      ? '$scheme://$formattedHost:${uri.port}'
      : '$scheme://$formattedHost';
}

/// Web stub where hosting a local TCP server is unsupported by browser sandboxes.
/// Persists opt-in Web Bridge URL so `alpha-bet.pages.dev/app/alpha/` can connect
/// to a running Alpha Desktop gateway.
class AlphaApiServerService {
  static final AlphaApiServerService _instance =
      AlphaApiServerService._internal();
  factory AlphaApiServerService() => _instance;
  AlphaApiServerService._internal();

  static const String webBridgeOrigin = 'https://alpha-bet.pages.dev';
  static const String webBridgeAppUrl = 'https://alpha-bet.pages.dev/app/alpha/';
  static const int defaultPort = 11480;
  static const int minTimeoutSeconds = 10;
  static const int maxTimeoutSeconds = 300;
  static const int defaultTimeoutSeconds = 90;
  static const int minBodyBytes = 256 * 1024;
  static const int maxAllowedBodyBytes = 8 * 1024 * 1024;
  static const int defaultMaxBodyBytes = 2 * 1024 * 1024;
  static const int maxRequestBodyBytes = defaultMaxBodyBytes;

  static const _webBridgeUrlPrefKey = 'alpha_web_bridge_url_v1';

  final ValueNotifier<bool> isRunning = ValueNotifier<bool>(false);
  final ValueNotifier<List<ApiServerLogEntry>> logs =
      ValueNotifier<List<ApiServerLogEntry>>(const []);

  String _webBridgeUrl = 'http://127.0.0.1:11480/v1';

  bool get isSupported => false;
  int get port => defaultPort;
  bool get allowLan => false;
  String get defaultModel => 'alpha/auto';
  bool get defaultStream => false;
  int get requestTimeoutSeconds => defaultTimeoutSeconds;
  int get maxBodyBytes => defaultMaxBodyBytes;
  List<String> get allowedOrigins => const [];
  bool get isWebBridgeEnabled => false;
  String get webBridgeUrl => _webBridgeUrl;
  String get token => '';
  String get baseUrl => 'http://127.0.0.1:11480/v1';

  bool isOriginAllowed(String? origin) => false;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = (prefs.getString(_webBridgeUrlPrefKey) ?? '').trim();
    if (saved.isNotEmpty) _webBridgeUrl = saved;
  }

  Future<void> updateConfig({
    int? port,
    bool? allowLan,
    String? defaultModel,
    bool? defaultStream,
    int? requestTimeoutSeconds,
    int? maxBodyBytes,
    List<String>? allowedOrigins,
  }) async {}

  Future<String?> addAllowedOrigin(String raw) async => null;
  Future<void> removeAllowedOrigin(String origin) async {}
  Future<void> setWebBridgeOriginEnabled(bool enabled) async {}

  Future<void> saveWebBridgeUrl(String rawUrl) async {
    final trimmed = rawUrl.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw ArgumentError('Gateway URL must start with http:// or https://');
    }
    _webBridgeUrl = trimmed.replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_webBridgeUrlPrefKey, _webBridgeUrl);
  }

  void clearLogs() {
    logs.value = const [];
  }

  Future<void> start({int? port, bool? allowLan}) async {
    throw UnsupportedError(
      'Local HTTP API server is only supported on native platforms.',
    );
  }

  Future<void> stop() async {}

  Future<String> regenerateToken() async => token;
}
