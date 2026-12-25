import 'package:alpha/core/constants.dart';
import 'package:alpha/models/internal_plugin.dart';
import 'package:alpha/screens/chat/prompt_service.dart';
import 'package:alpha/services/atl_service.dart';
import 'package:alpha/services/internal_plugin_service.dart';
import 'package:alpha/services/module_link_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  group('InternalPluginService', () {
    test('exposes internal v1.2.0 registry with defaults and persistence', () async {
      final service = InternalPluginService();
      final ids = InternalPluginService.registry.map((e) => e.id).toList();
      expect(ids, containsAll([
        InternalPluginService.atlId,
        InternalPluginService.webSearchId,
        InternalPluginService.contextCompressorId,
        InternalPluginService.localApiGatewayId,
        InternalPluginService.wakeWordId,
      ]));
      expect(
        InternalPluginService.registry.every(
          (e) => e.scope == PluginScope.internal,
        ),
        isTrue,
      );

      expect(await service.isEnabled(InternalPluginService.atlId), isTrue);
      expect(await service.isEnabled(InternalPluginService.webSearchId), isTrue);
      expect(await service.isEnabled(InternalPluginService.wakeWordId), isFalse);

      await service.setEnabled(InternalPluginService.webSearchId, false);
      expect(await service.isEnabled(InternalPluginService.webSearchId), isFalse);

      await expectLater(
        () => service.isEnabled('nonexistent_plugin'),
        throwsArgumentError,
      );
      await expectLater(
        () => service.setEnabled('nonexistent_plugin', true),
        throwsArgumentError,
      );

      await service.resetAll();
      expect(await service.isEnabled(InternalPluginService.webSearchId), isTrue);
    });

    test('disabling ATL plugin skips ATL rules and tags in PromptService', () async {
      await resetTestPreferences({
        PreferenceKeys.atlRules: '[concise]: Answer in one sentence.\n[code]: Use Dart.',
      });
      final pluginService = InternalPluginService();
      final promptService = PromptService(
        atlService: AtlService(),
        pluginService: pluginService,
      );

      expect(await promptService.listAvailableTags(), ['[concise]', '[code]']);
      final enabledPrompt = await promptService.buildSystemPrompt(
        'Explain [concise]',
        concise: true,
      );
      expect(enabledPrompt, contains('Answer in one sentence.'));

      await pluginService.setEnabled(InternalPluginService.atlId, false);
      expect(await promptService.listAvailableTags(), isEmpty);
      final disabledPrompt = await promptService.buildSystemPrompt(
        'Explain [concise]',
        concise: true,
      );
      expect(disabledPrompt, isNot(contains('Answer in one sentence.')));
    });
  });

  group('ModuleLinkService', () {
    test('includes core connector presets', () {
      final names = ModuleLinkService.presets.map((p) => p.name).toSet();
      expect(
        names,
        containsAll([
          'Facebook',
          'Gmail',
          'YouTube',
          'Shopee',
          'GitHub',
          'Google Drive',
        ]),
      );
    });

    test('validates http/https URLs strictly and rejects unsafe schemes', () {
      expect(
        ModuleLinkService.normalizeAndValidateUrl('https://github.com/ngkyann'),
        'https://github.com/ngkyann',
      );
      expect(
        ModuleLinkService.normalizeAndValidateUrl('http://127.0.0.1:8080/docs'),
        'http://127.0.0.1:8080/docs',
      );
      expect(
        ModuleLinkService.normalizeAndValidateUrl('shopee.vn'),
        'https://shopee.vn',
      );

      for (final unsafe in [
        '',
        '   ',
        'javascript:alert(1)',
        'JAVASCRIPT:void(0)',
        'data:text/html,<script>alert(1)</script>',
        'file:///etc/passwd',
        'intent://scan/#Intent;scheme=zxing;end',
        'ftp://files.example.com/a',
        'https://bad host.com',
        'https://',
      ]) {
        expect(
          () => ModuleLinkService.normalizeAndValidateUrl(unsafe),
          throwsFormatException,
          reason: 'Should reject "$unsafe"',
        );
      }
    });

    test('supports preset add, custom CRUD, pinning order, and deletion', () async {
      final service = ModuleLinkService();
      expect(await service.loadSavedLinks(), isEmpty);

      final preset = ModuleLinkService.presets.firstWhere(
        (p) => p.name == 'Shopee',
      );
      await service.addPreset(preset);
      final custom = await service.upsertLink(
        name: 'Alpha Docs',
        url: 'alpha-bet.pages.dev',
        note: 'Official site',
      );
      expect(custom.url, 'https://alpha-bet.pages.dev');

      var loaded = await service.loadSavedLinks();
      expect(loaded.map((e) => e.name).toList(), ['Alpha Docs', 'Shopee']);

      await service.togglePin(preset.id);
      loaded = await service.loadSavedLinks();
      expect(loaded.first.name, 'Shopee');
      expect(loaded.first.pinned, isTrue);

      await service.upsertLink(
        id: custom.id,
        name: 'Alpha Home',
        url: 'https://alpha-bet.pages.dev',
        note: 'Updated note',
      );
      loaded = await service.loadSavedLinks();
      expect(
        loaded.firstWhere((e) => e.id == custom.id).name,
        'Alpha Home',
      );

      await service.deleteLink(custom.id);
      loaded = await service.loadSavedLinks();
      expect(loaded.length, 1);
      expect(loaded.first.name, 'Shopee');
    });
  });
}
