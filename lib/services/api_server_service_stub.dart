import 'package:flutter/foundation.dart';

class ApiServerLogEntry {
  final DateTime timestamp;
  final String method;
  final String path;
  final int statusCode;
  final String detail;

  const ApiServerLogEntry({
    required this.timestamp,
    required this.method,
    required this.path,
    required this.statusCode,
    required this.detail,
  });
}

/// Web stub where local TCP server hosting is unsupported by browser sandboxes.
class AlphaApiServerService {
  static final AlphaApiServerService _instance =
      AlphaApiServerService._internal();
  factory AlphaApiServerService() => _instance;
  AlphaApiServerService._internal();

  final ValueNotifier<bool> isRunning = ValueNotifier<bool>(false);
  final ValueNotifier<List<ApiServerLogEntry>> logs =
      ValueNotifier<List<ApiServerLogEntry>>(const []);

  bool get isSupported => false;
  int get port => 11480;
  bool get allowLan => false;
  String get token => 'alpha_web_preview';
  String get baseUrl => 'http://127.0.0.1:11480/v1';

  Future<void> init() async {}

  Future<void> start({int port = 11480, bool allowLan = false}) async {
    throw UnsupportedError('Local HTTP API server is only supported on native platforms.');
  }

  Future<void> stop() async {}

  Future<String> regenerateToken() async => token;
}
