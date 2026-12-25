import 'dart:io';

import 'package:alpha/core/constants.dart';
import 'package:alpha/screens/skills_hub_screen.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/internal_plugin_service.dart';
import 'package:alpha/services/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

Future<void> _pumpAsync(WidgetTester tester, {int ticks = 25}) async {
  for (var i = 0; i < ticks; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
      break;
    }
  }
  await tester.pumpAndSettle();
}

void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences({
      PreferenceKeys.atlVersion: '1.0.4',
      PreferenceKeys.atlRules: '[concise]: Be brief.\n[code]: Return code only.',
    });
    tempDir = await Directory.systemTemp.createTemp('alpha_module_ui_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'mod.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows SQLite lock.
      }
    }
  });

  testWidgets('Module hub renders Skills, Plugins, and Link tabs cleanly on phone and desktop', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var atlUpdatedCount = 0;
    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: SkillsHubScreen(
          embedded: true,
          onAtlUpdated: () => atlUpdatedCount++,
        ),
      ),
    );
    await _pumpAsync(tester);

    expect(find.byKey(const ValueKey('embedded-module-pane')), findsOneWidget);
    expect(find.text('Module'), findsOneWidget);
    expect(find.byKey(const ValueKey('module-tab-skills')), findsOneWidget);
    expect(find.byKey(const ValueKey('module-tab-plugins')), findsOneWidget);
    expect(find.byKey(const ValueKey('module-tab-link')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Plugins tab.
    await tester.tap(find.byKey(const ValueKey('module-tab-plugins')));
    await _pumpAsync(tester);

    expect(find.byKey(const ValueKey('plugin-card-atl')), findsOneWidget);
    expect(find.textContaining('1.0.4'), findsOneWidget);
    expect(find.text('[concise]'), findsOneWidget);
    expect(find.byKey(const ValueKey('plugin-card-web_search')), findsOneWidget);

    // Toggle ATL off -> callback fires & tags disappear.
    await tester.tap(find.byKey(const ValueKey('plugin-switch-atl')));
    await _pumpAsync(tester);
    expect(atlUpdatedCount, 1);
    expect(
      await InternalPluginService().isEnabled(InternalPluginService.atlId),
      isFalse,
    );
    expect(find.text('[concise]'), findsNothing);

    // Scroll to verify remaining internal plugins & Wake Word toggle.
    final pluginsScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('plugin-card-context_compressor')),
      200,
      scrollable: pluginsScroll,
    );
    expect(
      find.byKey(const ValueKey('plugin-card-context_compressor')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('plugin-card-local_api_gateway')),
      200,
      scrollable: pluginsScroll,
    );
    expect(
      find.byKey(const ValueKey('plugin-card-local_api_gateway')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('plugin-switch-wake_word')),
      200,
      scrollable: pluginsScroll,
    );
    expect(find.byKey(const ValueKey('plugin-card-wake_word')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plugin-switch-wake_word')));
    await _pumpAsync(tester);
    expect(await SettingsService().getWakeWordEnabled(), isTrue);
    expect(tester.takeException(), isNull);

    // Switch to Link tab on wide desktop surface.
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('module-tab-link')));
    await tester.pump();
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (find.byKey(const ValueKey('module-add-link-btn')).evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();

    expect(find.text('Facebook'), findsOneWidget);
    expect(find.text('Gmail'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Shopee'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('Google Drive'), findsOneWidget);

    // Add preset Facebook -> appears in Added section.
    await tester.tap(find.byKey(const ValueKey('add-preset-preset-facebook')));
    await _pumpAsync(tester);
    expect(
      find.byKey(const ValueKey('saved-link-preset-facebook')),
      findsOneWidget,
    );

    // Open Add Link dialog, reject unsafe javascript: URL, then save valid URL.
    await tester.tap(find.byKey(const ValueKey('module-add-link-btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('link-dialog-name')),
      'My Docs',
    );
    await tester.enterText(
      find.byKey(const ValueKey('link-dialog-url')),
      'javascript:alert(1)',
    );
    await tester.tap(find.byKey(const ValueKey('link-dialog-save-btn')));
    await tester.pumpAndSettle();
    expect(find.textContaining('http://'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('link-dialog-url')),
      'https://alpha-bet.pages.dev',
    );
    await tester.tap(find.byKey(const ValueKey('link-dialog-save-btn')));
    await _pumpAsync(tester);
    expect(find.text('My Docs'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Verify phone width (360px) renders saved link cards with zero overflow.
    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  });
}
