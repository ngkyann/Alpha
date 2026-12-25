import 'dart:convert';
import 'dart:typed_data';

import 'package:alpha/core/constants.dart';
import 'package:alpha/platform/file_bridge_io.dart';
import 'package:alpha/services/agent_tool_service.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/api_key_pool_service.dart';
import 'package:alpha/services/api_server_service_io.dart';
import 'package:alpha/services/atl_service.dart';
import 'package:alpha/services/attachment/utils/archive_utils.dart';
import 'package:alpha/services/conversation_json_service.dart';
import 'package:alpha/services/secure_secret_store.dart';
import 'package:alpha/services/skill_service.dart';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SecureSecretStore.enableMemoryFallbackForTest();
    SecureSecretStore.resetFallbackForTest();
  });

  tearDown(() {
    SecureSecretStore.resetFallbackForTest();
    SecureSecretStore.enableMemoryFallbackForTest(enabled: false);
  });

  test('ApiKeyPoolService migrates legacy plaintext keys into SecureSecretStore and deletes plaintext copies', () async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.apiKey: 'AIzaSyLegacySecretKey123456',
    });

    final pool = ApiKeyPoolService();
    final accounts = await pool.loadAccounts();
    expect(accounts.length, 1);
    expect(accounts.first.apiKey, 'AIzaSyLegacySecretKey123456');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PreferenceKeys.apiKey), isNull);
    expect(prefs.getString(PreferenceKeys.apiKeyPool), isNull);

    final encrypted = await SecureSecretStore.read(PreferenceKeys.apiKeyPool);
    expect(encrypted, isNotNull);
    expect(encrypted, contains('AIzaSyLegacySecretKey123456'));
  });

  test('AiErrorClassifier.redactSecrets scrubs API keys, Bearer tokens, and secret query params', () {
    const raw =
        'Failed AIzaSySecretKey1234567890 AQ.AbCdEfGhIjKlMnOp sk-proj1234567890123456 '
        'nvapi-1234567890123456 gsk_1234567890123456 xai-1234567890123456 '
        'pplx-1234567890123456 hf_1234567890123456 Bearer eyJhbGciOiJIUzI1NiJ9 '
        'https://example.com?api_key=TOPSECRET123&ok=1';
    final scrubbed = AiErrorClassifier.redactSecrets(raw);

    expect(scrubbed, isNot(contains('AIzaSySecretKey1234567890')));
    expect(scrubbed, isNot(contains('AQ.AbCdEfGhIjKlMnOp')));
    expect(scrubbed, isNot(contains('sk-proj1234567890123456')));
    expect(scrubbed, isNot(contains('nvapi-1234567890123456')));
    expect(scrubbed, isNot(contains('gsk_1234567890123456')));
    expect(scrubbed, isNot(contains('xai-1234567890123456')));
    expect(scrubbed, isNot(contains('pplx-1234567890123456')));
    expect(scrubbed, isNot(contains('hf_1234567890123456')));
    expect(scrubbed, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
    expect(scrubbed, isNot(contains('TOPSECRET123')));
    expect(scrubbed, contains('[REDACTED]'));
    expect(scrubbed, contains('&ok=1'));

    final payload = AiErrorClassifier.toFriendlyPayload(
      '401 Unauthorized: Bearer sk-supersecretkey123456',
    );
    expect(payload.technicalDetail, isNot(contains('sk-supersecretkey123456')));
  });

  test('SSRF guard blocks localhost, non-canonical IPv4, IPv6 private/mapped, and allows public URLs', () {
    const blocked = [
      'http://localhost/admin',
      'http://localhost./admin',
      'http://127.0.0.1/secret',
      'http://127.1/secret',
      'http://2130706433/secret',
      'http://0x7f000001/secret',
      'http://0177.0.0.1/secret',
      'http://10.0.0.1/internal',
      'http://100.64.0.1/cgnat',
      'http://169.254.169.254/latest/meta-data',
      'http://172.16.0.1/internal',
      'http://192.168.1.1/router',
      'http://[::1]/loopback',
      'http://[::]/unspec',
      'http://[fc00::1]/ula',
      'http://[fe80::1]/link',
      'http://[::ffff:127.0.0.1]/mapped',
      'http://metadata.google.internal/computeMetadata/v1/',
      'file:///etc/passwd',
    ];
    for (final url in blocked) {
      expect(
        AgentToolService.isSafePublicUrl(url),
        isFalse,
        reason: 'Expected SSRF guard to block $url',
      );
    }

    expect(AgentToolService.isSafePublicUrl('https://example.com/page'), isTrue);
    expect(AgentToolService.isSafePublicUrl('https://api.github.com/repos'), isTrue);
  });

  test('fetchPublicUrlSafely blocks redirects to private metadata IPs and follows safe hops', () async {
    final mockClient = MockClient((req) async {
      if (req.url.toString() == 'https://public.example/redirect-bad') {
        return http.Response(
          '',
          302,
          headers: {'location': 'http://169.254.169.254/latest/meta-data'},
        );
      }
      if (req.url.toString() == 'https://public.example/redirect-good') {
        return http.Response(
          '',
          302,
          headers: {'location': 'https://public.example/final'},
        );
      }
      if (req.url.toString() == 'https://public.example/final') {
        return http.Response('ok-body', 200);
      }
      return http.Response('unexpected', 500);
    });

    Future<bool> fakeSafetyCheck(String url) async =>
        AgentToolService.isSafePublicUrl(url);

    await expectLater(
      AgentToolService.fetchPublicUrlSafely(
        mockClient,
        'https://public.example/redirect-bad',
        urlSafetyCheck: fakeSafetyCheck,
      ),
      throwsA(isA<StateError>()),
    );

    final okRes = await AgentToolService.fetchPublicUrlSafely(
      mockClient,
      'https://public.example/redirect-good',
      urlSafetyCheck: fakeSafetyCheck,
    );
    expect(okRes.statusCode, 200);
    expect(okRes.body, 'ok-body');
  });

  test('AlphaApiServerService generates strong 256-bit tokens and uses constant-time equality', () {
    final t1 = AlphaApiServerService.generateSecureToken();
    final t2 = AlphaApiServerService.generateSecureToken();
    expect(t1, startsWith('alpha_'));
    expect(t1.length, greaterThanOrEqualTo(48)); // alpha_ + 43 base64url chars
    expect(t1, isNot(t2));
    expect(AlphaApiServerService.constantTimeEquals('abc', 'abc'), isTrue);
    expect(AlphaApiServerService.constantTimeEquals('abc', 'abd'), isFalse);
    expect(AlphaApiServerService.constantTimeEquals('abc', 'abcd'), isFalse);
    expect(AlphaApiServerService.maxRequestBodyBytes, 2 * 1024 * 1024);
  });

  test('ArchiveUtils decodes normal ZIP and blocks ZIP bombs (count & compression ratio)', () {
    final normalArchive = Archive()
      ..addFile(ArchiveFile('note.txt', 5, utf8.encode('hello')));
    final normalBytes = Uint8List.fromList(ZipEncoder().encode(normalArchive));
    final decoded = ArchiveUtils.decode(normalBytes);
    expect(ArchiveUtils.readText(decoded, 'note.txt'), 'hello');

    final tooMany = Archive();
    for (var i = 0; i <= ArchiveUtils.maxEntryCount; i++) {
      tooMany.addFile(ArchiveFile('f$i.txt', 1, [65]));
    }
    final tooManyBytes = Uint8List.fromList(ZipEncoder().encode(tooMany));
    expect(
      () => ArchiveUtils.decode(tooManyBytes),
      throwsA(isA<ArchiveExtractionException>()),
    );

    final bombArchive = Archive()
      ..addFile(ArchiveFile('zeros.txt', 100000, List<int>.filled(100000, 0)));
    final bombBytes = Uint8List.fromList(ZipEncoder().encode(bombArchive));
    expect(
      () => ArchiveUtils.decode(bombBytes),
      throwsA(isA<ArchiveExtractionException>()),
    );
  });

  test('AtlService sanitizes control chars, checks raw SHA-256, and rejects mismatched digest', () async {
    SharedPreferences.setMockInitialValues({});
    const rules = '# ATL\x00\x07\n[TAG] Rule body\n';
    const sanitized = '# ATL\n[TAG] Rule body\n';
    final rawHash = sha256.convert(utf8.encode(rules)).toString();
    final sanitizedOnlyHash = sha256.convert(utf8.encode(sanitized)).toString();

    final client = MockClient((req) async {
      if (req.url == Uri.parse(AtlConstants.versionUrl)) {
        return http.Response('9.9.9', 200);
      }
      return http.Response(rules, 200);
    });

    final service = AtlService(httpClient: client);
    expect(
      await service.checkAndDownload(expectedSha256: 'deadbeef'),
      isFalse,
    );
    // Rejects digest computed only on sanitized text when raw payload contains control chars.
    expect(
      await service.checkAndDownload(expectedSha256: sanitizedOnlyHash),
      isFalse,
    );
    expect(
      await service.checkAndDownload(expectedSha256: rawHash),
      isTrue,
    );
    final local = await service.getLocalAtl();
    expect(local['rules'], sanitized);
  });

  test('FileBridge.sanitizeAttachmentId strips path traversal characters', () {
    expect(
      FileBridge.sanitizeAttachmentId('../../etc/passwd\x00'),
      isNot(contains('..')),
    );
    expect(
      FileBridge.sanitizeAttachmentId('../../etc/passwd'),
      isNot(contains('/')),
    );
    expect(FileBridge.sanitizeAttachmentId('   '), 'att');
  });

  test('SkillService and ConversationJsonService enforce import size limits', () async {
    final skillService = SkillService();
    final hugeSkill = 'a' * (SkillService.maxImportBytes + 10);
    await expectLater(
      skillService.importSkillsFromContent(hugeSkill),
      throwsA(isA<FormatException>()),
    );

    final jsonService = ConversationJsonService();
    final hugeJson = 'a' * (ConversationJsonService.maxImportBytes + 10);
    await expectLater(
      jsonService.importFromJsonString(hugeJson),
      throwsA(isA<FormatException>()),
    );
  });
}
