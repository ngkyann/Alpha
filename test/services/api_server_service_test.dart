import 'dart:convert';
import 'dart:io';

import 'package:alpha/services/api_server_service_io.dart';
import 'package:alpha/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    tempDir = await Directory.systemTemp.createTemp('alpha_api_server_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'srv.db'));
    AlphaApiServerService().clearLogs();
  });

  tearDown(() async {
    await AlphaApiServerService().stop();
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('normalizeAllowedOrigin strictly rejects wildcards, paths, and non-HTTP schemes', () {
    expect(normalizeAllowedOrigin('*'), isNull);
    expect(normalizeAllowedOrigin('https://*.pages.dev'), isNull);
    expect(normalizeAllowedOrigin('https://alpha-bet.pages.dev/app/alpha'), isNull);
    expect(normalizeAllowedOrigin('https://alpha-bet.pages.dev?x=1'), isNull);
    expect(normalizeAllowedOrigin('javascript:alert(1)'), isNull);
    expect(normalizeAllowedOrigin('ftp://example.com'), isNull);
    expect(
      normalizeAllowedOrigin('HTTPS://ALPHA-BET.PAGES.DEV/'),
      'https://alpha-bet.pages.dev',
    );
    expect(normalizeAllowedOrigin('http://127.0.0.1:8080'), 'http://127.0.0.1:8080');
  });

  test('AlphaApiServerService serves /health, enforces Bearer auth, and lists alpha/auto model', () async {
    final server = AlphaApiServerService();
    await server.start(port: 0, allowLan: false);

    expect(server.isRunning.value, isTrue);
    final base = 'http://127.0.0.1:${server.port}';

    final health = await http.get(Uri.parse('$base/health'));
    expect(health.statusCode, 200);
    final healthBody = jsonDecode(health.body) as Map<String, dynamic>;
    expect(healthBody['app'], 'Alpha');
    expect(healthBody['defaultModel'], 'alpha/auto');

    final unauth = await http.get(Uri.parse('$base/v1/models'));
    expect(unauth.statusCode, 401);

    final models = await http.get(
      Uri.parse('$base/v1/models'),
      headers: {'Authorization': 'Bearer ${server.token}'},
    );
    expect(models.statusCode, 200);
    final data = jsonDecode(models.body)['data'] as List<dynamic>;
    expect(data.any((m) => m['id'] == 'alpha/auto'), isTrue);

    final stats = await http.get(
      Uri.parse('$base/v1/stats'),
      headers: {'Authorization': 'Bearer ${server.token}'},
    );
    expect(stats.statusCode, 200);
    expect(server.logs.value.any((e) => e.isError && e.statusCode == 401), isTrue);
  });

  test('AlphaApiServerService enforces exact Origin allowlist, PNA preflight, and custom body limit', () async {
    final server = AlphaApiServerService();
    await server.updateConfig(
      defaultModel: 'gemini-2.5-flash',
      defaultStream: true,
      requestTimeoutSeconds: 45,
      maxBodyBytes: 256 * 1024,
      allowedOrigins: const [],
    );
    await server.setWebBridgeOriginEnabled(true);
    expect(server.isWebBridgeEnabled, isTrue);
    await server.start(port: 0, allowLan: false);

    final client = HttpClient();
    addTearDown(client.close);

    // Disallowed origin preflight -> 403 and NO Access-Control-Allow-Origin.
    final badReq = await client.openUrl(
      'OPTIONS',
      Uri.parse('http://127.0.0.1:${server.port}/v1/chat/completions'),
    );
    badReq.headers.set('Origin', 'https://evil.example.com');
    final badRes = await badReq.close();
    await badRes.drain<void>();
    expect(badRes.statusCode, 403);
    expect(badRes.headers.value('access-control-allow-origin'), isNull);

    // Allowlisted Web Bridge origin with Private Network Access preflight -> 204 + exact origin + PNA header.
    final goodReq = await client.openUrl(
      'OPTIONS',
      Uri.parse('http://127.0.0.1:${server.port}/v1/chat/completions'),
    );
    goodReq.headers
      ..set('Origin', AlphaApiServerService.webBridgeOrigin)
      ..set('Access-Control-Request-Private-Network', 'true');
    final goodRes = await goodReq.close();
    await goodRes.drain<void>();
    expect(goodRes.statusCode, 204);
    expect(
      goodRes.headers.value('access-control-allow-origin'),
      AlphaApiServerService.webBridgeOrigin,
    );
    expect(goodRes.headers.value('access-control-allow-origin'), isNot('*'));
    expect(
      goodRes.headers.value('access-control-allow-private-network'),
      'true',
    );

    // Request exceeding custom 256 KB limit -> 413.
    final oversize = jsonEncode({
      'messages': [
        {'role': 'user', 'content': 'x' * 270000},
      ],
    });
    final bigRes = await http.post(
      Uri.parse('http://127.0.0.1:${server.port}/v1/chat/completions'),
      headers: {
        'Authorization': 'Bearer ${server.token}',
        'Content-Type': 'application/json',
      },
      body: oversize,
    );
    expect(bigRes.statusCode, 413);
  });
}
