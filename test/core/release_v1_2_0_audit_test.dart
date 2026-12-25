import 'dart:io';

import 'package:alpha/core/app_policies.dart';
import 'package:alpha/core/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pubspec.yaml version is 1.2.0+3 and AppVersion parses it accurately', () {
    final raw = File('pubspec.yaml').readAsStringSync();
    final parsed = AppVersion.parseFromPubspec(raw);
    expect(parsed.version, '1.2.0');
    expect(parsed.buildNumber, '3');
  });

  test('AppPolicies bilingual content covers v1.2.0 features & security terms', () {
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
    expect(enSecurity, contains('NO wildcard CORS'));
    expect(enSecurity, contains('10,000'));

    final viTerms = AppPolicies.content(AppPolicyDocument.terms, isVi: true);
    final enTerms = AppPolicies.content(AppPolicyDocument.terms, isVi: false);
    expect(viTerms, contains('Source-Available'));
    expect(enTerms, contains('https://github.com/ngkyann/Alpha/releases'));
  });
}
