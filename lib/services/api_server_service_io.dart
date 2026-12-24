import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/app_dependencies.dart';
import '../models/chat_message.dart';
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

  const ApiServerLogEntry({
    required this.timestamp,
    required this.method,
    required this.path,
    required this.statusCode,
    required this.detail,
  });
}

/// Local OpenAI-compatible HTTP API gateway allowing external scripts/apps
/// (curl, Python, VSCode Continue, n8n, etc.) to call Alpha's Orchestrator + Key Pool.
class AlphaApiServerService {
  static final AlphaApiServerService _instance =
      AlphaApiServerService._internal();
  factory AlphaApiServerService() => _instance;
  AlphaApiServerService._internal();

  static const _tokenPrefKey = 'alpha_local_api_token_v1';
  static const _portPrefKey = 'alpha_local_api_port_v1';
  static const _allowLanPrefKey = 'alpha_local_api_allow_lan_v1';
  static const int maxRequestBodyBytes = 2 * 1024 * 1024; // 2 MB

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
  int _port = 11480;
  bool _allowLan = false;
  String _token = '';
  bool _initialized = false;

  bool get isSupported => true;
  int get port => _port;
  bool get allowLan => _allowLan;
  String get token => _token;
  String get baseUrl => 'http://${_allowLan ? "0.0.0.0" : "127.0.0.1"}:$_port/v1';

  Future<void> init() async {
    if (_initialized && _token.isNotEmpty) return;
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
    _port = prefs.getInt(_portPrefKey) ?? 11480;
    _allowLan = prefs.getBool(_allowLanPrefKey) ?? false;
    _initialized = true;
  }

  Future<String> regenerateToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = generateSecureToken();
    await SecureSecretStore.write(_tokenPrefKey, _token);
    await prefs.remove(_tokenPrefKey);
    return _token;
  }

  Future<void> start({int? port, bool? allowLan}) async {
    await init();
    if (_server != null) await stop();

    _port = port ?? _port;
    _allowLan = allowLan ?? _allowLan;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_portPrefKey, _port);
    await prefs.setBool(_allowLanPrefKey, _allowLan);

    final address =
        _allowLan ? InternetAddress.anyIPv4 : InternetAddress.loopbackIPv4;
    _server = await HttpServer.bind(address, _port);
    _port = _server!.port;
    isRunning.value = true;
    _appendLog('SYSTEM', 'BIND', 200, 'Listening on $baseUrl');

    unawaited(_serveLoop(_server!));
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    isRunning.value = false;
    if (server != null) {
      await server.close(force: true);
      _appendLog('SYSTEM', 'CLOSE', 200, 'Server stopped');
    }
  }

  void _appendLog(String method, String path, int status, String detail) {
    final next = [
      ApiServerLogEntry(
        timestamp: DateTime.now(),
        method: method,
        path: path,
        statusCode: status,
        detail: detail,
      ),
      ...logs.value,
    ];
    logs.value = next.take(40).toList(growable: false);
  }

  Future<void> _serveLoop(HttpServer server) async {
    await for (final request in server) {
      unawaited(_handleRequest(request));
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final res = request.response;
    res.headers
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('Cache-Control', 'no-store');

    if (request.method == 'OPTIONS') {
      res.statusCode = HttpStatus.noContent;
      await res.close();
      return;
    }

    final path = request.uri.path;
    if (path == '/health') {
      await _writeJson(res, HttpStatus.ok, {
        'status': 'ok',
        'app': 'Alpha',
        'localAiReady': localAi.isReady,
      });
      _appendLog(request.method, path, 200, 'Health check');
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
      _appendLog(request.method, path, 401, 'Unauthorized');
      return;
    }

    try {
      if (request.method == 'GET' && path == '/v1/models') {
        await _handleModels(res);
      } else if (request.method == 'GET' && path == '/v1/stats') {
        await _handleStats(res);
      } else if (request.method == 'POST' && path == '/v1/chat/completions') {
        await _handleChatCompletions(request, res);
      } else {
        await _writeJson(res, HttpStatus.notFound, {
          'error': {'message': 'Endpoint $path not found'},
        });
        _appendLog(request.method, path, 404, 'Not found');
      }
    } on _BadRequestException catch (e) {
      await _writeJson(res, HttpStatus.badRequest, {
        'error': {
          'message': e.message,
          'type': 'invalid_request_error',
        },
      });
      _appendLog(request.method, path, 400, e.message);
    } on _PayloadTooLargeException {
      await _writeJson(res, HttpStatus.requestEntityTooLarge, {
        'error': {
          'message': 'Request body exceeds 2 MB limit.',
          'type': 'invalid_request_error',
        },
      });
      _appendLog(request.method, path, 413, 'Payload too large');
    } catch (error) {
      final safeDetail = AiErrorClassifier.redactSecrets(error.toString());
      await _writeJson(res, HttpStatus.internalServerError, {
        'error': {'message': 'Internal server error'},
      });
      _appendLog(request.method, path, 500, safeDetail);
    }
  }

  Future<void> _handleModels(HttpResponse res) async {
    final poolService = ApiKeyPoolService();
    final discovery = ModelDiscoveryService();
    final accounts = await poolService.loadAccounts();
    final discovered = accounts.where((a) => a.enabled).isNotEmpty
        ? await discovery.getModelsForPool(accounts)
        : <AvailableAiModel>[];

    final models = <Map<String, dynamic>>[
      {
        'id': 'alpha/auto',
        'object': 'model',
        'owned_by': 'alpha-orchestrator',
      },
      ...discovered
          .where((m) => m.isUsableChatModel)
          .map(
            (m) => {
              'id': m.name,
              'object': 'model',
              'owned_by': m.providerId,
            },
          ),
    ];

    await _writeJson(res, HttpStatus.ok, {'object': 'list', 'data': models});
    _appendLog('GET', '/v1/models', 200, '${models.length} models');
  }

  Future<void> _handleStats(HttpResponse res) async {
    final stats = await ModelStatsService().listStatsSorted();
    await _writeJson(res, HttpStatus.ok, {
      'data': stats.map((s) => s.toMap()).toList(),
    });
    _appendLog('GET', '/v1/stats', 200, '${stats.length} entries');
  }

  Future<String> _readBodyWithLimit(HttpRequest request) async {
    final declared = request.contentLength;
    if (declared > maxRequestBodyBytes) {
      throw const _PayloadTooLargeException();
    }
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in request) {
      total += chunk.length;
      if (total > maxRequestBodyBytes) {
        throw const _PayloadTooLargeException();
      }
      builder.add(chunk);
    }
    return utf8.decode(builder.takeBytes());
  }

  Future<void> _handleChatCompletions(
    HttpRequest request,
    HttpResponse res,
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
    final requestedModel = (body['model'] ?? 'alpha/auto').toString().trim();
    final stream = body['stream'] as bool? ?? false;
    final rawMessages = rawMessagesValue as List<dynamic>? ?? const [];

    final chatMessages = <ChatMessage>[];
    String? callerSystemPrompt;
    for (final raw in rawMessages) {
      if (raw is! Map) continue;
      final role = (raw['role'] ?? 'user').toString();
      final content = (raw['content'] ?? '').toString();
      if (role == 'system') {
        callerSystemPrompt = content;
        continue;
      }
      chatMessages.add(
        ChatMessage(
          role: role == 'assistant' ? ChatRole.assistant : ChatRole.user,
          content: content,
        ),
      );
    }

    if (chatMessages.isEmpty) {
      await _writeJson(res, HttpStatus.badRequest, {
        'error': {'message': 'messages array must not be empty'},
      });
      _appendLog('POST', '/v1/chat/completions', 400, 'Empty messages');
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

    final lastUserText = chatMessages.last.content;
    final isAuto = requestedModel.isEmpty || requestedModel == 'alpha/auto';

    final orchestrator = Orchestrator(localAi, statsService: statsService);
    final decision = await orchestrator.orchestrate(
      userInput: lastUserText,
      availableModels: discovered,
      captureMemory: true,
      autoRecallEnabled: autoRecall,
    );

    final skills = await SkillService().matchSkillsForPrompt(lastUserText);
    final promptService = PromptService(atlService: AtlService());
    final systemPrompt = callerSystemPrompt ??
        await promptService.buildSystemPrompt(
          lastUserText,
          concise: true,
          skillInstructions: skills.map((s) => s.instructions).toList(),
          memoryContext: autoRecall ? decision.recalledMemories : const [],
        );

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

    if (stream) {
      res.statusCode = HttpStatus.ok;
      res.headers
        ..contentType = ContentType('text', 'event-stream', charset: 'utf-8')
        ..set('Cache-Control', 'no-cache');

      await for (final chunk in manager.sendStream(
        chatMessages,
        systemPrompt: systemPrompt,
      )) {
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
      }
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
      _appendLog(
        'POST',
        '/v1/chat/completions',
        200,
        'SSE → ${manager.activeModel ?? requestedModel}',
      );
      return;
    }

    final buffer = StringBuffer();
    await for (final chunk in manager.sendStream(
      chatMessages,
      systemPrompt: systemPrompt,
    )) {
      buffer.write(chunk);
    }

    final activeModel = manager.activeModel ?? requestedModel;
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
    _appendLog('POST', '/v1/chat/completions', 200, 'JSON → $activeModel');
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
