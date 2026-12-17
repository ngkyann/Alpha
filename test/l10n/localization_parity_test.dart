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

    final placeholderRegex = RegExp(r'\{[a-zA-Z0-9_]+\}');
    for (final key in enKeys) {
      final enPlaceholders = placeholderRegex
          .allMatches(enMap[key].toString())
          .map((m) => m.group(0))
          .toSet();
      final viPlaceholders = placeholderRegex
          .allMatches(viMap[key].toString())
          .map((m) => m.group(0))
          .toSet();
      expect(
        viPlaceholders,
        enPlaceholders,
        reason: 'Placeholder mismatch for key "$key"',
      );
    }
  });
}
