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
  });

  tearDown(() async {
    await AlphaApiServerService().stop();
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('AlphaApiServerService serves /health, enforces Bearer auth, and lists alpha/auto model', () async {
    final server = AlphaApiServerService();
    await server.start(port: 0, allowLan: false);

    expect(server.isRunning.value, isTrue);
    final base = 'http://127.0.0.1:${server.port}';

    final health = await http.get(Uri.parse('$base/health'));
    expect(health.statusCode, 200);
    expect(jsonDecode(health.body)['app'], 'Alpha');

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
  });
}
