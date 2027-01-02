import 'dart:convert';
import 'dart:io';

import 'package:alpha/core/app_policies.dart';
import 'package:alpha/core/app_version.dart';
import 'package:alpha/models/ai_generation_config.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('pubspec.yaml version is 2.0.1+8 and AppVersion matches it', () async {
    final raw = File('pubspec.yaml').readAsStringSync();
    final parsed = AppVersion.parseFromPubspec(raw);
    expect(parsed.version, '2.0.1');
    expect(parsed.buildNumber, '8');

    final versionFile = File('Version');
    if (versionFile.existsSync()) {
      expect(versionFile.readAsStringSync().trim(), parsed.version);
    }

    await AppVersion.loadFromPubspec();
    expect(AppVersion.isLoaded, isTrue);
    expect(AppVersion.version, parsed.version);
    expect(AppVersion.buildNumber, parsed.buildNumber);
    expect(AppVersion.display, 'v2.0.1');

    await AppVersion.loadFromPubspec(overrideContent: 'version: 9.8.7+42\n');
    expect(AppVersion.version, '9.8.7');
    expect(AppVersion.buildNumber, '42');
    // Restore default compile-time state for subsequent tests.
    await AppVersion.loadFromPubspec();
  });

  test('AppPolicies bilingual content covers v2.0.0 & v1.1 policy terms', () {
    final viPrivacy = AppPolicies.content(AppPolicyDocument.privacy, isVi: true);
    final enPrivacy = AppPolicies.content(AppPolicyDocument.privacy, isVi: false);
    expect(viPrivacy, contains('.alpha.zip'));
    expect(viPrivacy, contains('Memory Summary'));
    expect(viPrivacy, contains('24h'));
    expect(enPrivacy, contains('OFF by default'));
    expect(enPrivacy, contains('never raced in parallel'));

    final viSecurity = AppPolicies.content(AppPolicyDocument.security, isVi: true);
    final enSecurity = AppPolicies.content(AppPolicyDocument.security, isVi: false);
    expect(viSecurity, contains('https://alpha-bet.pages.dev'));
    expect(viSecurity, contains('403'));
    expect(viSecurity, contains('50:1'));
    expect(enSecurity, contains('NO wildcard CORS'));
    expect(enSecurity, contains('10,000'));
    expect(enSecurity, contains('100:1'));

    final viTerms = AppPolicies.content(AppPolicyDocument.terms, isVi: true);
    final enTerms = AppPolicies.content(AppPolicyDocument.terms, isVi: false);
    expect(viTerms, contains('Source-Available'));
    expect(enTerms, contains('https://github.com/ngkyann/Alpha/releases'));
  });

  test('AiGenerationConfig clamps contextLimit up to 1M tokens and safe ranges', () {
    const tooHigh = AiGenerationConfig(
      temperature: 9.0,
      topP: 2.5,
      topK: 999,
      maxOutputTokens: 999999,
      contextLimit: 2500000,
    );
    final normHigh = tooHigh.normalized();
    expect(normHigh.temperature, 2.0);
    expect(normHigh.topP, 1.0);
    expect(normHigh.topK, 200);
    expect(normHigh.maxOutputTokens, 131072);
    expect(normHigh.contextLimit, 1000000);

    const exact1M = AiGenerationConfig(contextLimit: 1000000);
    expect(exact1M.normalized().contextLimit, 1000000);

    const tooLow = AiGenerationConfig(
      temperature: -1.0,
      topP: -0.5,
      topK: 0,
      maxOutputTokens: 1,
      contextLimit: 128,
    );
    final normLow = tooLow.normalized();
    expect(normLow.temperature, 0.0);
    expect(normLow.topP, 0.0);
    expect(normLow.topK, 1);
    expect(normLow.maxOutputTokens, 64);
    expect(normLow.contextLimit, 1024);
  });

  test('pubspec.yaml enforces slim deps, llama_cpp-only hook, and keeps Local AI', () {
    final doc = loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
    final deps = doc['dependencies'] as YamlMap;
    expect(deps.containsKey('googleai_dart'), isFalse);
    expect(deps.containsKey('uuid'), isFalse);
    expect(deps.containsKey('flutter_highlight'), isFalse);
    expect(deps.containsKey('highlight'), isTrue);

    final flutterSection = doc['flutter'] as YamlMap;
    final assets = flutterSection['assets'] as YamlList;
    expect(assets.contains('pubspec.yaml'), isFalse);

    final modelAsset = assets.whereType<YamlMap>().firstWhere(
      (a) => a['path'] == 'assets/models/Monitor.gguf',
    );
    final platforms = (modelAsset['platforms'] as YamlList).toList();
    expect(platforms, containsAll(['android', 'ios', 'windows', 'macos', 'linux']));
    expect(platforms, isNot(contains('web')));

    final runtimes =
        (((doc['hooks'] as YamlMap)['user_defines'] as YamlMap)['llamadart']
            as YamlMap)['llamadart_native_runtimes'] as YamlList;
    expect(runtimes.toList(), ['llama_cpp']);
  });

  test('Web manifest, icons deduplication, and sqflite_sw.js stay clean', () {
    final manifest =
        jsonDecode(File('web/manifest.json').readAsStringSync()) as Map;
    final icons = (manifest['icons'] as List).cast<Map>();
    expect(icons, isNotEmpty);
    for (final icon in icons) {
      final src = icon['src'] as String;
      expect(
        File('web/$src').existsSync(),
        isTrue,
        reason: 'Missing icon referenced by web/manifest.json: $src',
      );
    }

    final hashes = <String, String>{};
    for (final entity in Directory('web/icons').listSync().whereType<File>()) {
      if (!entity.path.endsWith('.png')) continue;
      final digest = sha256.convert(entity.readAsBytesSync()).toString();
      expect(
        hashes.containsKey(digest),
        isFalse,
        reason:
            'Duplicate web icon found: ${entity.path} matches ${hashes[digest]}',
      );
      hashes[digest] = entity.path;
    }

    final swJs = File('web/sqflite_sw.js').readAsStringSync();
    expect(swJs.contains('sourceMappingURL'), isFalse);
  });

  test('Android, Windows MSI, CI workflow, and README stay aligned', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('isMinifyEnabled = true'));
    expect(gradle, contains('isShrinkResources = true'));
    expect(gradle, contains('localeFilters += listOf("en", "vi")'));
    expect(gradle, contains('debugSymbolLevel = "NONE"'));
    expect(gradle, contains('pdfium.wasm'));
    expect(gradle, contains('pdfium_worker.js'));
    expect(File('android/app/proguard-rules.pro').existsSync(), isTrue);

    final wxsRaw = File('windows/installer/Alpha.wxs').readAsStringSync();
    expect(() => XmlDocument.parse(wxsRaw), returnsNormally);
    expect(wxsRaw, contains('CompressionLevel="high"'));
    expect(wxsRaw, contains('VersionNT64 &gt;= 603'));
    expect(wxsRaw, contains('<ReserveCost'));
    expect(wxsRaw, contains('RunLocal="\$(var.ReserveBytes)"'));

    final ci = File('.github/workflows/release.yml').readAsStringSync();
    expect(ci, contains('variant: [full, lite]'));
    expect(ci, contains('--no-source-maps'));
    expect(ci, contains('--split-debug-info=build/symbols --obfuscate'));
    expect(ci, contains('--dart-define=APP_VERSION='));
    expect(ci, contains('ReserveBytes='));

    final readme = File('README.md').readAsStringSync();
    expect(readme, contains('v2.0.1+8'));
    expect(readme, contains('Yêu cầu hệ thống & dung lượng trống'));
    expect(readme, contains('ReserveCost'));
    expect(readme, contains('-lite.apk'));
    expect(readme, contains('-lite.{zip,msi}'));
  });
}
