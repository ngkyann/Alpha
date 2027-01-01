import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/app_dependencies.dart';
import '../core/app_version.dart';
import '../models/ai_generation_config.dart';
import '../models/chat_message.dart';
import '../models/orchestration_plan.dart';
import '../screens/chat/prompt_service.dart';
import 'ai_exceptions.dart';
import 'ai_manager.dart';
import 'ai_rotation_manager.dart';
import 'api_key_pool_service.dart';
import 'atl_service.dart';
import 'model_discovery_service.dart';
import 'model_stats_service.dart';
import 'orchestrator.dart';
import 'secure_secret_store.dart';
import 'settings_service.dart';
import 'skill_service.dart';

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

/// Validates and normalizes an explicit HTTP/HTTPS origin (rejects `*` wildcard,
/// paths, queries, fragments, and non-HTTP schemes). Returns `null` if invalid.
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

/// Local OpenAI-compatible HTTP API gateway allowing external scripts/apps
/// (curl, Python, JS/Fetch, VSCode Continue, Cursor, and the opt-in Web Bridge)
/// to call Alpha's Orchestrator + Key Pool.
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

  static const _tokenPrefKey = 'alpha_local_api_token_v1';
  static const _portPrefKey = 'alpha_local_api_port_v1';
  static const _allowLanPrefKey = 'alpha_local_api_allow_lan_v1';
  static const _defaultModelPrefKey = 'alpha_local_api_default_model_v1';
  static const _defaultStreamPrefKey = 'alpha_local_api_default_stream_v1';
  static const _timeoutPrefKey = 'alpha_local_api_timeout_sec_v1';
  static const _maxBodyPrefKey = 'alpha_local_api_max_body_bytes_v1';
  static const _allowedOriginsPrefKey = 'alpha_local_api_allowed_origins_v1';
  static const _webBridgeUrlPrefKey = 'alpha_web_bridge_url_v1';

  /// Generates a 256-bit cryptographically secure Bearer token.
  static String generateSecureToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return 'alpha_${base64UrlEncode(bytes).replaceAll('=', '')}';
  }

  /// Constant-time comparison to avoid leaking Bearer tokens via timing.
  static bool constantTimeEquals(String a, String b) {
    final ab = utf8.encode(a);
    final bb = utf8.encode(b);
    var diff = ab.length ^ bb.length;
    final maxLen = ab.length > bb.length ? ab.length : bb.length;
    for (var i = 0; i < maxLen; i++) {
      final av = i < ab.length ? ab[i] : 0;
      final bv = i < bb.length ? bb[i] : 0;
      diff |= av ^ bv;
    }
    return diff == 0;
  }

  final ValueNotifier<bool> isRunning = ValueNotifier<bool>(false);
  final ValueNotifier<List<ApiServerLogEntry>> logs =
      ValueNotifier<List<ApiServerLogEntry>>(const []);

  HttpServer? _server;
  int _port = defaultPort;
  bool _allowLan = false;
  String _defaultModel = 'alpha/auto';
  bool _defaultStream = false;
  int _requestTimeoutSeconds = defaultTimeoutSeconds;
  int _maxBodyBytes = defaultMaxBodyBytes;
  List<String> _allowedOrigins = const [];
  String _webBridgeUrl = 'http://127.0.0.1:11480/v1';
  String _token = '';
  bool _initialized = false;
  Future<void>? _initFuture;
  final Set<void Function()> _activeCancels = {};

  bool get isSupported => true;
  int get port => _port;
  bool get allowLan => _allowLan;
  String get defaultModel => _defaultModel;
  bool get defaultStream => _defaultStream;
  int get requestTimeoutSeconds => _requestTimeoutSeconds;
  int get maxBodyBytes => _maxBodyBytes;
  List<String> get allowedOrigins => List.unmodifiable(_allowedOrigins);
  bool get isWebBridgeEnabled => _allowedOrigins.contains(webBridgeOrigin);
  String get webBridgeUrl => _webBridgeUrl;
  String get token => _token;
  String get baseUrl => 'http://${_allowLan ? "0.0.0.0" : "127.0.0.1"}:$_port/v1';

  bool isOriginAllowed(String? origin) {
    if (origin == null || origin.isEmpty) return false;
    final normalized = normalizeAllowedOrigin(origin);
    if (normalized == null) return false;
    return _allowedOrigins.contains(normalized);
  }

  Future<void> init() {
    if (_initialized && _token.isNotEmpty) return Future<void>.value();
    return _initFuture ??= _initInternal().whenComplete(() {
      _initFuture = null;
    });
  }

  Future<void> _initInternal() async {
    final prefs = await SharedPreferences.getInstance();
    var savedToken =
        await SecureSecretStore.readWithLegacyMigration(
          _tokenPrefKey,
          prefs: prefs,
        ) ??
        '';
    if (savedToken.isEmpty) {
      savedToken = generateSecureToken();
      await SecureSecretStore.write(_tokenPrefKey, savedToken);
    }
    _token = savedToken;
    _port = prefs.getInt(_portPrefKey) ?? defaultPort;
    _allowLan = prefs.getBool(_allowLanPrefKey) ?? false;
    final savedModel = (prefs.getString(_defaultModelPrefKey) ?? '').trim();
    _defaultModel = savedModel.isEmpty ? 'alpha/auto' : savedModel;
    _defaultStream = prefs.getBool(_defaultStreamPrefKey) ?? false;
    _requestTimeoutSeconds =
        (prefs.getInt(_timeoutPrefKey) ?? defaultTimeoutSeconds).clamp(
          minTimeoutSeconds,
          maxTimeoutSeconds,
        );
    _maxBodyBytes = (prefs.getInt(_maxBodyPrefKey) ?? defaultMaxBodyBytes)
        .clamp(minBodyBytes, maxAllowedBodyBytes);

    final rawOrigins = prefs.getStringList(_allowedOriginsPrefKey) ?? const [];
    final sanitized = <String>{};
    for (final origin in rawOrigins) {
      final norm = normalizeAllowedOrigin(origin);
      if (norm != null) sanitized.add(norm);
    }
    _allowedOrigins = sanitized.toList(growable: false);

    final savedBridgeUrl = (prefs.getString(_webBridgeUrlPrefKey) ?? '').trim();
    if (savedBridgeUrl.isNotEmpty) {
      _webBridgeUrl = savedBridgeUrl;
    }
    _initialized = true;
  }

  Future<String> regenerateToken() async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final nextToken = generateSecureToken();
    final persisted = await SecureSecretStore.write(_tokenPrefKey, nextToken);
    _token = nextToken;
    if (persisted) {
      await prefs.remove(_tokenPrefKey);
    }
    return _token;
  }

  Future<void> updateConfig({
    int? port,
    bool? allowLan,
    String? defaultModel,
    bool? defaultStream,
    int? requestTimeoutSeconds,
    int? maxBodyBytes,
    List<String>? allowedOrigins,
  }) async {
    await init();
    final prefs = await SharedPreferences.getInstance();

    if (port != null && port >= 0 && port <= 65535) {
      _port = port;
      await prefs.setInt(_portPrefKey, _port);
    }
    if (allowLan != null) {
      _allowLan = allowLan;
      await prefs.setBool(_allowLanPrefKey, _allowLan);
    }
    if (defaultModel != null) {
      final trimmed = defaultModel.trim();
      _defaultModel = trimmed.isEmpty ? 'alpha/auto' : trimmed;
      await prefs.setString(_defaultModelPrefKey, _defaultModel);
    }
    if (defaultStream != null) {
      _defaultStream = defaultStream;
      await prefs.setBool(_defaultStreamPrefKey, _defaultStream);
    }
    if (requestTimeoutSeconds != null) {
      _requestTimeoutSeconds = requestTimeoutSeconds.clamp(
        minTimeoutSeconds,
        maxTimeoutSeconds,
      );
      await prefs.setInt(_timeoutPrefKey, _requestTimeoutSeconds);
    }
    if (maxBodyBytes != null) {
      _maxBodyBytes = maxBodyBytes.clamp(minBodyBytes, maxAllowedBodyBytes);
      await prefs.setInt(_maxBodyPrefKey, _maxBodyBytes);
    }
    if (allowedOrigins != null) {
      final next = <String>{};
      for (final raw in allowedOrigins) {
        final norm = normalizeAllowedOrigin(raw);
        if (norm == null) {
          throw ArgumentError(
            'Invalid origin "$raw". Wildcard "*" and paths are not permitted.',
          );
        }
        next.add(norm);
      }
      _allowedOrigins = next.toList(growable: false);
      await prefs.setStringList(_allowedOriginsPrefKey, _allowedOrigins);
    }
  }

  Future<String?> addAllowedOrigin(String raw) async {
    await init();
    final normalized = normalizeAllowedOrigin(raw);
    if (normalized == null) {
      return 'Invalid origin. Use exact http(s)://host[:port] without "*" or paths.';
    }
    if (_allowedOrigins.contains(normalized)) return null;
    await updateConfig(allowedOrigins: [..._allowedOrigins, normalized]);
    return null;
  }

  Future<void> removeAllowedOrigin(String origin) async {
    await init();
    final next = _allowedOrigins.where((o) => o != origin).toList();
    await updateConfig(allowedOrigins: next);
  }

  Future<void> setWebBridgeOriginEnabled(bool enabled) async {
    await init();
    final next = _allowedOrigins.where((o) => o != webBridgeOrigin).toList();
    if (enabled) next.insert(0, webBridgeOrigin);
    await updateConfig(allowedOrigins: next);
  }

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

  Future<void> _lifecycleQueue = Future<void>.value();

  Future<void> start({int? port, bool? allowLan}) {
    final run = _lifecycleQueue.then((_) => _startInternal(port: port, allowLan: allowLan));
    _lifecycleQueue = run.then<void>((_) {}, onError: (_, _) {});
    return run;
  }

  Future<void> _startInternal({int? port, bool? allowLan}) async {
    await init();
    if (_server != null) await _stopInternal();

    final candidatePort = (port != null && port >= 0 && port <= 65535)
        ? port
        : _port;
    final candidateAllowLan = allowLan ?? _allowLan;
    final address = candidateAllowLan
        ? InternetAddress.anyIPv4
        : InternetAddress.loopbackIPv4;
    final bound = await HttpServer.bind(address, candidatePort);
    _server = bound;
    _port = bound.port;
    _allowLan = candidateAllowLan;
    if (candidatePort > 0 || allowLan != null) {
      await updateConfig(
        port: candidatePort > 0 ? _port : null,
        allowLan: allowLan,
      );
    }
    isRunning.value = true;
    _appendLog('SYSTEM', 'BIND', 200, 'Listening on $baseUrl');

    unawaited(_serveLoop(bound));
  }

  Future<void> stop() {
    final run = _lifecycleQueue.then((_) => _stopInternal());
    _lifecycleQueue = run.then<void>((_) {}, onError: (_, _) {});
    return run;
  }

  Future<void> _stopInternal() async {
    final server = _server;
    _server = null;
    isRunning.value = false;
    final cancels = List<void Function()>.from(_activeCancels);
    _activeCancels.clear();
    for (final cancel in cancels) {
      cancel();
    }
    if (server != null) {
      await server.close(force: true);
      _appendLog('SYSTEM', 'CLOSE', 200, 'Server stopped');
    }
  }

  void _appendLog(
    String method,
    String path,
    int status,
    String detail, {
    int latencyMs = 0,
  }) {
    final next = [
      ApiServerLogEntry(
        timestamp: DateTime.now(),
        method: method,
        path: path,
        statusCode: status,
        detail: detail,
        latencyMs: latencyMs,
      ),
      ...logs.value,
    ];
    logs.value = next.take(60).toList(growable: false);
  }

  Future<void> _serveLoop(HttpServer server) async {
    try {
      await for (final request in server) {
        unawaited(_handleRequest(request));
      }
    } catch (error) {
      final safe = AiErrorClassifier.redactSecrets(error.toString());
      _appendLog('SYSTEM', 'ERROR', 500, 'Server loop error: $safe');
    } finally {
      if (identical(_server, server)) {
        _server = null;
        isRunning.value = false;
      }
    }
  }

  void _applyCorsAndPnaHeaders(HttpRequest request, HttpResponse res) {
    res.headers
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('Cache-Control', 'no-store')
      ..set('Vary', 'Origin');

    final rawOrigin = request.headers.value('origin');
    if (rawOrigin == null || !isOriginAllowed(rawOrigin)) return;

    final matchedOrigin = normalizeAllowedOrigin(rawOrigin);
    if (matchedOrigin == null) return;

    // Exact origin allowlist only — strictly NEVER emit wildcard "*".
    res.headers
      ..set('Access-Control-Allow-Origin', matchedOrigin)
      ..set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
      ..set('Access-Control-Allow-Headers', 'Authorization, Content-Type')
      ..set('Access-Control-Max-Age', '600');

    final reqPna = request.headers
        .value('access-control-request-private-network')
        ?.toLowerCase();
    if (reqPna == 'true') {
      res.headers.set('Access-Control-Allow-Private-Network', 'true');
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final stopwatch = Stopwatch()..start();
    final res = request.response;
    final path = request.uri.path;
    _applyCorsAndPnaHeaders(request, res);

    if (request.method == 'OPTIONS') {
      final rawOrigin = request.headers.value('origin');
      if (rawOrigin != null && !isOriginAllowed(rawOrigin)) {
        final safeOrigin = rawOrigin
            .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
            .trim();
        final preview = safeOrigin.length > 120
            ? '${safeOrigin.substring(0, 120)}…'
            : safeOrigin;
        res.statusCode = HttpStatus.forbidden;
        await res.close();
        _appendLog(
          'OPTIONS',
          path,
          403,
          'Rejected origin: $preview',
          latencyMs: stopwatch.elapsedMilliseconds,
        );
        return;
      }
      res.statusCode = HttpStatus.noContent;
      await res.close();
      return;
    }

    if (path == '/health') {
      await _writeJson(res, HttpStatus.ok, {
        'status': 'ok',
        'app': 'Alpha',
        'version': AppVersion.version,
        'localAiReady': localAi.isReady,
        'defaultModel': _defaultModel,
      });
      _appendLog(
        request.method,
        path,
        200,
        'Health check',
        latencyMs: stopwatch.elapsedMilliseconds,
      );
      return;
    }

    // Require constant-time Bearer token match for all /v1/* endpoints.
    final auth = request.headers.value(HttpHeaders.authorizationHeader) ?? '';
    if (!constantTimeEquals(auth, 'Bearer $_token')) {
      await _writeJson(res, HttpStatus.unauthorized, {
        'error': {
          'message': 'Unauthorized. Provide Authorization: Bearer <alpha_token>.',
          'type': 'invalid_request_error',
        },
      });
      _appendLog(
        request.method,
        path,
        401,
        'Unauthorized',
        latencyMs: stopwatch.elapsedMilliseconds,
      );
      return;
    }

    final respState = _ResponseState();
    try {
      if (request.method == 'GET' && path == '/v1/models') {
        await _handleModels(res, stopwatch);
      } else if (request.method == 'GET' && path == '/v1/stats') {
        await _handleStats(res, stopwatch);
      } else if (request.method == 'POST' && path == '/v1/chat/completions') {
        await _handleChatCompletions(request, res, stopwatch, respState);
      } else {
        await _writeJson(res, HttpStatus.notFound, {
          'error': {'message': 'Endpoint $path not found'},
        });
        _appendLog(
          request.method,
          path,
          404,
          'Not found',
          latencyMs: stopwatch.elapsedMilliseconds,
        );
      }
    } on TimeoutException {
      if (!respState.headersSent) {
        await _writeJson(res, HttpStatus.gatewayTimeout, {
          'error': {
            'message': 'Request timed out after ${_requestTimeoutSeconds}s.',
            'type': 'timeout_error',
          },
        });
      } else if (!respState.closed) {
        respState.closed = true;
        try {
          res.write(
            'data: ${jsonEncode({'error': {'message': 'Request timed out after ${_requestTimeoutSeconds}s.', 'type': 'timeout_error'}})}\n\ndata: [DONE]\n\n',
          );
          await res.close();
        } catch (_) {}
      }
      _appendLog(
        request.method,
        path,
        504,
        'Timeout (${_requestTimeoutSeconds}s)',
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    } on _BadRequestException catch (e) {
      if (!respState.headersSent) {
        await _writeJson(res, HttpStatus.badRequest, {
          'error': {
            'message': e.message,
            'type': 'invalid_request_error',
          },
        });
      }
      _appendLog(
        request.method,
        path,
        400,
        e.message,
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    } on _PayloadTooLargeException {
      final mb = (_maxBodyBytes / (1024 * 1024)).toStringAsFixed(2);
      if (!respState.headersSent) {
        await _writeJson(res, HttpStatus.requestEntityTooLarge, {
          'error': {
            'message': 'Request body exceeds $mb MB limit.',
            'type': 'invalid_request_error',
          },
        });
      }
      _appendLog(
        request.method,
        path,
        413,
        'Payload too large (> $mb MB)',
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    } catch (error) {
      final safeDetail = AiErrorClassifier.redactSecrets(error.toString());
      if (!respState.headersSent) {
        await _writeJson(res, HttpStatus.internalServerError, {
          'error': {'message': 'Internal server error'},
        });
      } else if (!respState.closed) {
        respState.closed = true;
        try {
          res.write(
            'data: ${jsonEncode({'error': {'message': 'Upstream stream failed', 'type': 'server_error'}})}\n\ndata: [DONE]\n\n',
          );
          await res.close();
        } catch (_) {}
      }
      _appendLog(
        request.method,
        path,
        500,
        safeDetail,
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    }
  }

  Future<void> _handleModels(HttpResponse res, Stopwatch stopwatch) async {
    final poolService = ApiKeyPoolService();
    final discovery = ModelDiscoveryService();
    final accounts = await poolService.loadAccounts();
    final discovered = accounts.where((a) => a.enabled).isNotEmpty
        ? await discovery.getModelsForPool(accounts)
        : <AvailableAiModel>[];

    final seenIds = <String>{'alpha/auto'};
    final models = <Map<String, dynamic>>[
      {
        'id': 'alpha/auto',
        'object': 'model',
        'owned_by': 'alpha-orchestrator',
      },
    ];
    for (final m in discovered) {
      if (!m.isUsableChatModel || !seenIds.add(m.name)) continue;
      models.add({
        'id': m.name,
        'object': 'model',
        'owned_by': m.providerId,
      });
    }

    await _writeJson(res, HttpStatus.ok, {'object': 'list', 'data': models});
    _appendLog(
      'GET',
      '/v1/models',
      200,
      '${models.length} models',
      latencyMs: stopwatch.elapsedMilliseconds,
    );
  }

  Future<void> _handleStats(HttpResponse res, Stopwatch stopwatch) async {
    final stats = await ModelStatsService().listStatsSorted();
    await _writeJson(res, HttpStatus.ok, {
      'data': stats.map((s) => s.toMap()).toList(),
    });
    _appendLog(
      'GET',
      '/v1/stats',
      200,
      '${stats.length} entries',
      latencyMs: stopwatch.elapsedMilliseconds,
    );
  }

  Future<String> _readBodyWithLimit(HttpRequest request) async {
    final declared = request.contentLength;
    if (declared > _maxBodyBytes) {
      throw const _PayloadTooLargeException();
    }
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in request) {
      total += chunk.length;
      if (total > _maxBodyBytes) {
        throw const _PayloadTooLargeException();
      }
      builder.add(chunk);
    }
    try {
      return utf8.decode(builder.takeBytes());
    } on FormatException {
      throw const _BadRequestException('Request body must be valid UTF-8.');
    }
  }

  String _extractOpenAiContentText(Object? rawContent) {
    if (rawContent is String) return rawContent;
    if (rawContent is List) {
      final buf = StringBuffer();
      for (final part in rawContent) {
        if (part is String) {
          if (buf.isNotEmpty) buf.write('\n');
          buf.write(part);
        } else if (part is Map) {
          final type = (part['type'] ?? '').toString();
          final text = part['text'];
          if ((type.isEmpty || type == 'text') && text is String) {
            if (buf.isNotEmpty) buf.write('\n');
            buf.write(text);
          }
        }
      }
      return buf.toString();
    }
    return rawContent?.toString() ?? '';
  }

  Future<void> _handleChatCompletions(
    HttpRequest request,
    HttpResponse res,
    Stopwatch stopwatch,
    _ResponseState respState,
  ) async {
    final bodyText = await _readBodyWithLimit(request);
    final dynamic decoded;
    try {
      decoded = jsonDecode(bodyText);
    } on FormatException {
      throw const _BadRequestException('Invalid JSON body.');
    }
    if (decoded is! Map) {
      throw const _BadRequestException('Request body must be a JSON object.');
    }
    final body = Map<String, dynamic>.from(decoded);
    final rawMessagesValue = body['messages'];
    if (rawMessagesValue != null && rawMessagesValue is! List) {
      throw const _BadRequestException('messages must be a JSON array.');
    }
    final rawModel = (body['model'] ?? '').toString().trim();
    final requestedModel = rawModel.isEmpty ? _defaultModel : rawModel;
    final rawStream = body['stream'];
    if (rawStream != null && rawStream is! bool) {
      throw const _BadRequestException('stream must be a boolean.');
    }
    final stream = rawStream as bool? ?? _defaultStream;
    final rawMessages = rawMessagesValue as List<dynamic>? ?? const [];

    final tempRaw = body['temperature'];
    final topPRaw = body['top_p'];
    final maxTokensRaw = body['max_completion_tokens'] ?? body['max_tokens'];
    for (final entry in rawMessages) {
      if (entry is! Map) {
        throw const _BadRequestException('Each message must be a JSON object.');
      }
    }
    final generationConfig =
        (tempRaw is num || topPRaw is num || maxTokensRaw is num)
        ? AiGenerationConfig(
            temperature: tempRaw is num && tempRaw.isFinite
                ? tempRaw.toDouble()
                : 0.7,
            topP: topPRaw is num && topPRaw.isFinite
                ? topPRaw.toDouble()
                : 0.95,
            maxOutputTokens: maxTokensRaw is num && maxTokensRaw.isFinite
                ? maxTokensRaw.toInt()
                : null,
          ).normalized()
        : null;

    final chatMessages = <ChatMessage>[];
    String? callerSystemPrompt;
    for (final raw in rawMessages) {
      if (raw is! Map) continue;
      final role = (raw['role'] ?? 'user').toString();
      final content = _extractOpenAiContentText(raw['content']);
      if (role == 'system') {
        callerSystemPrompt = callerSystemPrompt == null
            ? content
            : '$callerSystemPrompt\n\n$content';
        continue;
      }
      chatMessages.add(
        ChatMessage(
          role: role == 'assistant' ? ChatRole.assistant : ChatRole.user,
          content: role == 'tool' ? '[Tool Result]:\n$content' : content,
        ),
      );
    }

    if (chatMessages.isEmpty) {
      await _writeJson(res, HttpStatus.badRequest, {
        'error': {'message': 'messages array must not be empty'},
      });
      _appendLog(
        'POST',
        '/v1/chat/completions',
        400,
        'Empty messages',
        latencyMs: stopwatch.elapsedMilliseconds,
      );
      return;
    }

    final poolService = ApiKeyPoolService();
    final settingsService = SettingsService();
    final accounts = await poolService.loadAccounts();
    final strategy = await poolService.loadRotationStrategy();
    final tierPref = await poolService.loadKeyTierPreference();
    final autoRecall = await settingsService.getAutoRecallEnabled();
    final discovery = ModelDiscoveryService();
    final statsService = ModelStatsService();
    final discovered = accounts.where((a) => a.enabled).isNotEmpty
        ? await discovery.getModelsForPool(accounts)
        : <AvailableAiModel>[];

    ChatMessage? lastUserMessage;
    for (var i = chatMessages.length - 1; i >= 0; i--) {
      if (chatMessages[i].role == ChatRole.user) {
        lastUserMessage = chatMessages[i];
        break;
      }
    }
    final lastUserText = lastUserMessage?.content ?? '';
    final isAuto = requestedModel.isEmpty || requestedModel == 'alpha/auto';

    final orchestrator = Orchestrator(localAi, statsService: statsService);
    final OrchestrationDecision decision;
    try {
      decision = await orchestrator.orchestrate(
        userInput: lastUserText,
        availableModels: discovered,
        captureMemory: false,
        autoRecallEnabled: autoRecall,
      );
    } finally {
      orchestrator.dispose();
    }

    final String systemPrompt;
    if (callerSystemPrompt != null) {
      systemPrompt = callerSystemPrompt;
    } else {
      final skills = await SkillService().matchSkillsForPrompt(lastUserText);
      final atlService = AtlService();
      try {
        final promptService = PromptService(atlService: atlService);
        systemPrompt = await promptService.buildSystemPrompt(
          lastUserText,
          concise: true,
          skillInstructions: skills.map((s) => s.instructions).toList(),
          memoryContext: autoRecall ? decision.recalledMemories : const [],
        );
      } finally {
        atlService.dispose();
      }
    }

    final manager = AiRotationManager(
      accounts: accounts,
      discoveredModels: discovered,
      mode: isAuto ? AiMode.auto : AiMode.manual,
      strategy: strategy,
      manualModel: isAuto ? null : requestedModel,
      localService: localAi,
      modelDiscovery: discovery,
      modelStatsService: statsService,
      orchestratorRanking: decision.rankedModels,
      currentIntent: decision.intent,
      tierPreference: tierPref,
      preferPaidSlot: decision.isSensitivePrompt,
    );

    final completionId = 'chatcmpl-${const Uuid().v4().substring(0, 12)}';
    final created = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final timeoutDuration = Duration(seconds: _requestTimeoutSeconds);

    if (stream) {
      res.statusCode = HttpStatus.ok;
      res.headers
        ..contentType = ContentType('text', 'event-stream', charset: 'utf-8')
        ..set('Cache-Control', 'no-cache');
      respState.headersSent = true;

      final done = Completer<void>();
      StreamSubscription<String>? sub;
      var cancelled = false;
      var writeChain = Future<void>.value();

      void cancelUpstream([Object? error]) {
        if (cancelled) return;
        cancelled = true;
        final s = sub;
        sub = null;
        if (s != null) unawaited(s.cancel());
        if (!done.isCompleted) {
          if (error != null) {
            done.completeError(error);
          } else {
            done.complete();
          }
        }
      }

      _activeCancels.add(cancelUpstream);
      final timer = Timer(
        timeoutDuration,
        () => cancelUpstream(
          TimeoutException('Request timed out after ${_requestTimeoutSeconds}s.'),
        ),
      );
      unawaited(
        res.done.then((_) => cancelUpstream(), onError: (_) => cancelUpstream()),
      );

      try {
        sub = manager
            .sendStream(
              chatMessages,
              systemPrompt: systemPrompt,
              generationConfig: generationConfig,
            )
            .listen(
              (chunk) {
                if (cancelled) return;
                writeChain = writeChain.then((_) async {
                  if (cancelled) return;
                  final activeModel = manager.activeModel ?? requestedModel;
                  final event = jsonEncode({
                    'id': completionId,
                    'object': 'chat.completion.chunk',
                    'created': created,
                    'model': activeModel,
                    'choices': [
                      {
                        'index': 0,
                        'delta': {'content': chunk},
                        'finish_reason': null,
                      },
                    ],
                  });
                  res.write('data: $event\n\n');
                  await res.flush();
                }).catchError((Object e) {
                  cancelUpstream(e);
                });
              },
              onError: (Object err, StackTrace st) {
                if (!done.isCompleted) done.completeError(err, st);
              },
              onDone: () {
                if (!done.isCompleted) done.complete();
              },
              cancelOnError: true,
            );
        await done.future;
        await writeChain;
        if (!cancelled) {
          final doneEvent = jsonEncode({
            'id': completionId,
            'object': 'chat.completion.chunk',
            'created': created,
            'model': manager.activeModel ?? requestedModel,
            'choices': [
              {'index': 0, 'delta': {}, 'finish_reason': 'stop'},
            ],
          });
          res.write('data: $doneEvent\n\ndata: [DONE]\n\n');
          await res.close();
          respState.closed = true;
          _appendLog(
            'POST',
            '/v1/chat/completions',
            200,
            'SSE → ${manager.activeModel ?? requestedModel}',
            latencyMs: stopwatch.elapsedMilliseconds,
          );
        }
      } finally {
        timer.cancel();
        _activeCancels.remove(cancelUpstream);
        final s = sub;
        sub = null;
        if (s != null) await s.cancel();
        manager.activeRoute.dispose();
      }
      return;
    }

    final buffer = StringBuffer();
    final done = Completer<void>();
    StreamSubscription<String>? sub;
    var cancelled = false;

    void cancelUpstream([Object? error]) {
      if (cancelled) return;
      cancelled = true;
      final s = sub;
      sub = null;
      if (s != null) unawaited(s.cancel());
      if (!done.isCompleted) {
        if (error != null) {
          done.completeError(error);
        } else {
          done.complete();
        }
      }
    }

    _activeCancels.add(cancelUpstream);
    final timer = Timer(
      timeoutDuration,
      () => cancelUpstream(
        TimeoutException('Request timed out after ${_requestTimeoutSeconds}s.'),
      ),
    );
    unawaited(
      res.done.then((_) => cancelUpstream(), onError: (_) => cancelUpstream()),
    );

    final String activeModel;
    try {
      sub = manager
          .sendStream(
            chatMessages,
            systemPrompt: systemPrompt,
            generationConfig: generationConfig,
          )
          .listen(
            buffer.write,
            onError: (Object err, StackTrace st) {
              if (!done.isCompleted) done.completeError(err, st);
            },
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
            cancelOnError: true,
          );
      await done.future;
      activeModel = manager.activeModel ?? requestedModel;
    } finally {
      timer.cancel();
      _activeCancels.remove(cancelUpstream);
      final s = sub;
      sub = null;
      if (s != null) await s.cancel();
      manager.activeRoute.dispose();
    }
    if (cancelled) return;

    await _writeJson(res, HttpStatus.ok, {
      'id': completionId,
      'object': 'chat.completion',
      'created': created,
      'model': activeModel,
      'choices': [
        {
          'index': 0,
          'message': {'role': 'assistant', 'content': buffer.toString()},
          'finish_reason': 'stop',
        },
      ],
      'alpha_orchestrator': {
        'intent': decision.intent.name,
        'rationale': decision.rationale,
        'skills': decision.activatedSkillNames,
      },
    });
    respState.headersSent = true;
    respState.closed = true;
    _appendLog(
      'POST',
      '/v1/chat/completions',
      200,
      'JSON → $activeModel',
      latencyMs: stopwatch.elapsedMilliseconds,
    );
  }

  Future<void> _writeJson(
    HttpResponse res,
    int statusCode,
    Map<String, dynamic> data,
  ) async {
    res.statusCode = statusCode;
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode(data));
    await res.close();
  }
}

class _PayloadTooLargeException implements Exception {
  const _PayloadTooLargeException();
}

class _BadRequestException implements Exception {
  final String message;
  const _BadRequestException(this.message);
}

class _ResponseState {
  bool headersSent = false;
  bool closed = false;
}
