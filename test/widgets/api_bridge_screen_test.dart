import 'package:alpha/screens/api_bridge_screen.dart';
import 'package:alpha/services/api_server_service_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
    final server = AlphaApiServerService();
    await server.init();
    await server.updateConfig(allowedOrigins: const []);
    server.clearLogs();
  });

  testWidgets(
    'ApiBridgeScreen validates wildcard origins, toggles Web Bridge preset, and switches snippet tabs',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildTestApp(child: const ApiBridgeScreen()));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('api-advanced-config-card')),
        findsOneWidget,
      );

      // Reject wildcard "*".
      await tester.enterText(
        find.byKey(const ValueKey('api-origin-input')),
        '*',
      );
      await tester.tap(find.byKey(const ValueKey('api-add-origin-btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Invalid origin'), findsOneWidget);

      // Toggle official Web Bridge preset.
      await tester.tap(
        find.byKey(const ValueKey('api-web-bridge-preset-switch')),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('origin-chip-https://alpha-bet.pages.dev')),
        findsOneWidget,
      );

      // Switch snippets via dropdown (JavaScript / Fetch, VSCode Continue / Cursor).
      await tester.ensureVisible(
        find.byKey(const ValueKey('api-snippet-dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('api-snippet-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('JavaScript / Fetch').last);
      await tester.pumpAndSettle();
      final jsSnippet = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      expect(jsSnippet.data, contains('await fetch'));

      await tester.tap(find.byKey(const ValueKey('api-snippet-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('VSCode Continue / Cursor').last);
      await tester.pumpAndSettle();
      final continueSnippet = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      expect(continueSnippet.data, contains('Alpha Local Gateway'));
    },
  );
}
