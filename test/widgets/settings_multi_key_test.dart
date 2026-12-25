import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/services/api_key_pool_service.dart';
import 'package:alpha/widgets/alpha_signature_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  testWidgets('Add API Key auto-detects provider without URL and hides URL for popular presets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp(child: const SettingsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-keys')));
    await tester.pumpAndSettle();

    expect(find.text('No API Keys Configured Yet'), findsOneWidget);

    await tester.tap(find.text('Add API Key'));
    await tester.pumpAndSettle();

    // Popular preset shows no-URL reassurance and hides Base URL field.
    expect(
      find.text('No URL required — Alpha uses the official endpoint automatically.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'Base URL'), findsNothing);

    // Pasting an OpenRouter key auto-detects OpenRouter.
    await tester.enterText(
      find.widgetWithText(TextField, 'API Key'),
      'sk-or-v1-demo9988',
    );
    await tester.pumpAndSettle();
    expect(find.text('Detected: OpenRouter'), findsOneWidget);

    // Switching to Custom OpenAI-Compatible reveals Base URL field.
    await tester.tap(find.text('OpenAI-Compatible'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Base URL'), findsOneWidget);

    // Switch back to OpenRouter and save without entering any URL.
    await tester.tap(find.widgetWithText(ChoiceChip, 'OpenRouter'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Label'),
      'My OpenRouter',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('My OpenRouter'), findsOneWidget);
    expect(find.text('1/1 keys active'), findsOneWidget);

    final pool = await ApiKeyPoolService().loadAccounts();
    expect(pool.length, 1);
    expect(pool.first.providerId, 'openrouter');
    expect(pool.first.baseUrlOverride, isNull);
  });

  testWidgets('Batch import is removed and provider guides use icons without Add/Free labels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp(child: const SettingsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-keys')));
    await tester.pumpAndSettle();

    expect(find.text('Import Multiple Keys'), findsNothing);
    expect(find.text('Add'), findsNothing);
    expect(find.text('Free'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is AlphaSignatureIcon && w.glyph == AlphaSignatureGlyph.freeKey,
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is AlphaSignatureIcon && w.glyph == AlphaSignatureGlyph.paidKey,
      ),
      findsWidgets,
    );
  });
}
