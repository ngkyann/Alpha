import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('English and Vietnamese ARB files share identical keys and placeholders', () async {
    final enRaw = await File('lib/l10n/app_en.arb').readAsString();
    final viRaw = await File('lib/l10n/app_vi.arb').readAsString();

    final enMap = Map<String, dynamic>.from(jsonDecode(enRaw) as Map);
    final viMap = Map<String, dynamic>.from(jsonDecode(viRaw) as Map);

    final enKeys = enMap.keys.where((k) => !k.startsWith('@')).toSet();
    final viKeys = viMap.keys.where((k) => !k.startsWith('@')).toSet();

    expect(viKeys.difference(enKeys), isEmpty, reason: 'Extra keys in VI');
    expect(enKeys.difference(viKeys), isEmpty, reason: 'Missing keys in VI');

    // No orphan @metadata entries left after pruning ARB keys.
    for (final entry in {'en': enMap, 'vi': viMap}.entries) {
      final baseKeys = entry.value.keys.where((k) => !k.startsWith('@')).toSet();
      final orphanMeta = entry.value.keys
          .where((k) => k.startsWith('@') && !k.startsWith('@@'))
          .where((k) => !baseKeys.contains(k.substring(1)))
          .toList();
      expect(
        orphanMeta,
        isEmpty,
        reason: 'Orphan metadata keys in ${entry.key}: $orphanMeta',
      );
    }

    final placeholderRegex = RegExp(r'\{[a-zA-Z0-9_]+\}');
    for (final key in enKeys) {
      final enValue = enMap[key].toString();
      final viValue = viMap[key].toString();
      expect(enValue.trim(), isNotEmpty, reason: 'Empty EN string for "$key"');
      expect(viValue.trim(), isNotEmpty, reason: 'Empty VI string for "$key"');

      final enPlaceholders = placeholderRegex
          .allMatches(enValue)
          .map((m) => m.group(0))
          .toSet();
      final viPlaceholders = placeholderRegex
          .allMatches(viValue)
          .map((m) => m.group(0))
          .toSet();
      expect(
        viPlaceholders,
        enPlaceholders,
        reason: 'Placeholder mismatch for key "$key"',
      );
    }
  });

  test('No unused ARB keys accumulate in lib/l10n', () async {
    final enRaw = await File('lib/l10n/app_en.arb').readAsString();
    final enMap = Map<String, dynamic>.from(jsonDecode(enRaw) as Map);
    final keys = enMap.keys.where((k) => !k.startsWith('@')).toList();

    final buffer = StringBuffer();
    for (final dir in [Directory('lib'), Directory('test')]) {
      await for (final entity in dir.list(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.contains('${Platform.pathSeparator}l10n${Platform.pathSeparator}')) {
          continue;
        }
        buffer.writeln(await entity.readAsString());
      }
    }
    final corpus = buffer.toString();

    final unused = keys
        .where((k) => !RegExp('\\b${RegExp.escape(k)}\\b').hasMatch(corpus))
        .toList();
    expect(unused, isEmpty, reason: 'Unused ARB keys detected: $unused');
  });
}
