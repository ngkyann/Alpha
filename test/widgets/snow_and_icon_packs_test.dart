import 'package:alpha/core/responsive.dart';
import 'package:alpha/core/theme_manager.dart';
import 'package:alpha/widgets/alpha_icons.dart';
import 'package:alpha/widgets/composer.dart';
import 'package:alpha/widgets/seasonal_ambient_overlay.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
    await ThemeManager().setIconPack(AppIconPack.alpha);
    await ThemeManager().setSeasonalEffectsEnabled(false);
    SeasonalEffectsController.instance.resetForTest();
  });

  tearDown(() async {
    await ThemeManager().setTheme(AppThemeMode.dark);
    await ThemeManager().setIconPack(AppIconPack.alpha);
    await ThemeManager().setSeasonalEffectsEnabled(false);
    SeasonalEffectsController.instance.resetForTest();
  });

  test('Desktop reading area is widened beyond legacy 860px', () {
    expect(AppBreakpoints.readingMaxWidth, greaterThanOrEqualTo(1040));
  });

  testWidgets(
    'Icon packs change actual vector drawing geometry, caps, joins, halo, and corner ornaments',
    (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          child: const Scaffold(
            body: Center(child: AlphaIcon(AlphaIcons.search, size: 24)),
          ),
        ),
      );
      await tester.pump();

      CustomPaint paintOf() => tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(AlphaIcon),
          matching: find.byType(CustomPaint),
        ),
      );

      final alphaPainter = paintOf().painter as AlphaVectorPainter;
      expect(alphaPainter.strokeCap, StrokeCap.round);
      expect(alphaPainter.strokeJoin, StrokeJoin.round);
      expect(alphaPainter.washAlpha, greaterThan(0));
      expect(alphaPainter.haloAlpha, 0.0);
      expect(alphaPainter.hasSeasonOrnament, isFalse);

      await ThemeManager().setIconPack(AppIconPack.minimal);
      await tester.pump();
      final minimalPainter = paintOf().painter as AlphaVectorPainter;
      expect(minimalPainter.strokeCap, StrokeCap.square);
      expect(minimalPainter.strokeJoin, StrokeJoin.miter);
      expect(minimalPainter.washAlpha, 0.0);
      expect(minimalPainter.iconScale, lessThan(1.0));
      expect(minimalPainter.strokeWeight, lessThan(alphaPainter.strokeWeight));

      await ThemeManager().setIconPack(AppIconPack.seasonal);
      await tester.pump();
      final seasonalPainter = paintOf().painter as AlphaVectorPainter;
      expect(seasonalPainter.haloAlpha, greaterThan(0));
      expect(seasonalPainter.hasSeasonOrnament, isTrue);

      await ThemeManager().setIconPack(AppIconPack.defaultFlutter);
      await tester.pump();
      expect(
        find.descendant(of: find.byType(AlphaIcon), matching: find.byType(Icon)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Winter snow is dense with bottom snowbank, responds to pointer swipe, and Composer send melts frost',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await ThemeManager().setTheme(AppThemeMode.seasonal);
      await ThemeManager().setSeasonalEffectsEnabled(true);
      await tester.pumpWidget(
        buildTestApp(
          child: SeasonalAmbientOverlay(
            nowOverride: DateTime(2026, 12, 25),
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: Composer(
                  onSend: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 32));

      final snowPaint = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('seasonal-particles-winter')),
      );
      final painter = snowPaint.painter as SeasonParticlePainter;
      expect(painter.particleCount, greaterThanOrEqualTo(100));
      expect(painter.snowColumnCount, greaterThanOrEqualTo(48));

      final beforeSum = painter.snowColumns.reduce((a, b) => a + b);

      // Plain mouse hover (no left click) must NOT disturb snowbank or falling flakes.
      final listener = tester.widget<Listener>(
        find.descendant(
          of: find.byType(SeasonalAmbientOverlay),
          matching: find.byType(Listener),
        ).first,
      );
      expect(listener.onPointerHover, isNull);

      final hoverGesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await hoverGesture.addPointer(location: const Offset(300, 790));
      await hoverGesture.moveTo(const Offset(600, 790));
      await tester.pump(const Duration(milliseconds: 16));
      await hoverGesture.removePointer();

      final afterHoverSum = painter.snowColumns.reduce((a, b) => a + b);
      expect(afterHoverSum, greaterThanOrEqualTo(beforeSum - 0.01));

      // Left-click + drag near the bottom edge sweeps accumulated snow aside.
      final dragGesture = await tester.startGesture(
        const Offset(300, 790),
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryButton,
      );
      await dragGesture.moveTo(const Offset(450, 788));
      await dragGesture.moveTo(const Offset(600, 790));
      await dragGesture.up();
      await tester.pump(const Duration(milliseconds: 32));

      final afterSum = painter.snowColumns.reduce((a, b) => a + b);
      expect(afterSum, lessThan(afterHoverSum));

      // Send a message from Composer and verify frost melts partially.
      final beforeFrost =
          SeasonalEffectsController.instance.composerFrostLevel.value;
      final beforeRev =
          SeasonalEffectsController.instance.composerMeltRevision.value;

      await tester.enterText(
        find.byKey(const ValueKey('composer-input')),
        'Hello winter!',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('composer-send-btn')));
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        SeasonalEffectsController.instance.composerMeltRevision.value,
        beforeRev + 1,
      );
      expect(
        SeasonalEffectsController.instance.composerFrostLevel.value,
        lessThan(beforeFrost),
      );
    },
  );
}
