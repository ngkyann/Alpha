import 'package:alpha/core/app_season.dart';
import 'package:alpha/core/constants.dart';
import 'package:alpha/core/theme_manager.dart';
import 'package:alpha/screens/module/plugins_tab.dart';
import 'package:alpha/widgets/alpha_icons.dart';
import 'package:alpha/widgets/seasonal_ambient_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
    await ThemeManager().setIconPack(AppIconPack.alpha);
    await ThemeManager().setSeasonalEffectsEnabled(false);
    await ThemeManager().setTheme(AppThemeMode.dark);
  });

  tearDown(() async {
    await ThemeManager().setIconPack(AppIconPack.alpha);
    await ThemeManager().setSeasonalEffectsEnabled(false);
    await ThemeManager().setTheme(AppThemeMode.dark);
  });

  test('AppSeason resolves months accurately and locks seasonal theme to current season', () {
    expect(AppSeason.current(DateTime(2026, 12, 25)), AppSeason.winter);
    expect(AppSeason.current(DateTime(2026, 1, 15)), AppSeason.winter);
    expect(AppSeason.current(DateTime(2026, 4, 10)), AppSeason.spring);
    expect(AppSeason.current(DateTime(2026, 7, 20)), AppSeason.summer);
    expect(AppSeason.current(DateTime(2026, 10, 5)), AppSeason.autumn);

    final tm = ThemeManager();
    final winterTheme = tm.getTheme(
      AppThemeMode.seasonal,
      nowOverride: DateTime(2026, 12, 25),
    );
    final springTheme = tm.getTheme(
      AppThemeMode.seasonal,
      nowOverride: DateTime(2026, 4, 10),
    );
    expect(winterTheme.colorScheme.primary, AppSeason.winter.accentColor);
    expect(springTheme.colorScheme.primary, AppSeason.spring.accentColor);
  });

  testWidgets('AlphaIcon switches live across 4 icon packs and keeps prefixIcon compact', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildTestApp(
        child: const TextField(
          decoration: InputDecoration(
            prefixIcon: AlphaIcon(AlphaIcons.search, size: 18),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // prefixIcon must NOT stretch AlphaIcon to 48x48.
    final customPaintSize = tester.getSize(
      find.descendant(
        of: find.byType(AlphaIcon),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(customPaintSize.width, 18.0);
    expect(customPaintSize.height, 18.0);

    // Switching to Flutter Default renders native Icon widget.
    await ThemeManager().setIconPack(AppIconPack.defaultFlutter);
    await tester.pump();
    expect(
      find.descendant(of: find.byType(AlphaIcon), matching: find.byType(Icon)),
      findsOneWidget,
    );

    // Switching to Minimal & Seasonal renders pure-Dart CustomPaint cleanly.
    await ThemeManager().setIconPack(AppIconPack.minimal);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(AlphaIcon),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );

    await ThemeManager().setIconPack(AppIconPack.seasonal);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(AlphaIcon),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
  });

  testWidgets('SeasonalAmbientOverlay renders particles only when enabled', (
    tester,
  ) async {
    await ThemeManager().setTheme(AppThemeMode.seasonal);
    await tester.pumpWidget(
      buildTestApp(
        child: SeasonalAmbientOverlay(
          nowOverride: DateTime(2026, 12, 25),
          child: const Text('Workspace'),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('seasonal-particles-winter')),
      findsNothing,
    );

    await ThemeManager().setSeasonalEffectsEnabled(true);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('seasonal-particles-winter')),
      findsOneWidget,
    );

    // Light, Dark, and Gray themes also get subtle ambient effects.
    await ThemeManager().setTheme(AppThemeMode.light);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('seasonal-particles-light')),
      findsOneWidget,
    );

    await ThemeManager().setTheme(AppThemeMode.dark);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('seasonal-particles-dark')),
      findsOneWidget,
    );

    await ThemeManager().setTheme(AppThemeMode.gray);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('seasonal-particles-gray')),
      findsOneWidget,
    );

    await ThemeManager().setSeasonalEffectsEnabled(false);
    await tester.pump();
  });

  testWidgets('Module Plugins ATL tag chips open searchable inspector with full tag purposes', (
    tester,
  ) async {
    await resetTestPreferences({
      PreferenceKeys.atlVersion: '0.2',
      PreferenceKeys.atlRules:
          '[tag]: Show structured tag block.\n[list]: Format items as a bullet list.\n[result]: Highlight final answer.',
    });
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: const Scaffold(body: ModulePluginsTab()),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('plugin-atl-tags-btn')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plugin-atl-tag-[list]')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('atl-tags-inspector-dialog')),
      findsOneWidget,
    );
    expect(find.text('Format items as a bullet list.'), findsOneWidget);
    expect(find.text('Highlight final answer.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
