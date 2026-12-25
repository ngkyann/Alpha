import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/services/settings_service.dart';
import 'package:alpha/services/typing_smoother.dart';
import 'package:alpha/widgets/ai_controls_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  group('TypingSmoother speed presets & bounds', () {
    test('defines consistent Slow/Normal/Fast presets clamped within [100, 1000]', () {
      expect(TypingSmoother.minSpeedCps, 100);
      expect(TypingSmoother.slowSpeedCps, 300);
      expect(TypingSmoother.normalSpeedCps, 600);
      expect(TypingSmoother.fastSpeedCps, 900);
      expect(TypingSmoother.maxSpeedCps, 1000);
      expect(TypingSmoother.defaultSpeedCps, TypingSmoother.normalSpeedCps);

      expect(TypingSmoother.clampSpeedCps(10), 100);
      expect(TypingSmoother.clampSpeedCps(5000), 1000);
      expect(TypingSmoother.clampSpeedCps(450), 450);

      expect(TypingSmoother.presetForCps(300), TypingSpeedPreset.slow);
      expect(TypingSmoother.presetForCps(600), TypingSpeedPreset.normal);
      expect(TypingSmoother.presetForCps(900), TypingSpeedPreset.fast);
      expect(TypingSmoother.presetForCps(450), isNull);
    });

    test('Fast emits faster than Normal and Slow while keeping Vietnamese/emoji intact', () {
      final text =
          'Xin chào thế giới Tiếng Việt 👨‍👩‍👧‍👦 🚀 ' * 12;

      int emittedInTicks(int cps, int ticks) {
        final s = TypingSmoother()..append(text);
        final buf = StringBuffer();
        for (var i = 0; i < ticks; i++) {
          buf.write(s.popNextSlice(speedCps: cps));
        }
        return buf.toString().characters.length;
      }

      final slowCount = emittedInTicks(TypingSmoother.slowSpeedCps, 4);
      final normalCount = emittedInTicks(TypingSmoother.normalSpeedCps, 4);
      final fastCount = emittedInTicks(TypingSmoother.fastSpeedCps, 4);

      expect(normalCount, greaterThan(slowCount));
      expect(fastCount, greaterThan(normalCount));
    });

    test('AiGenerationConfig & SettingsService persist and clamp typingSpeedCps', () async {
      expect(AiGenerationConfig.balanced.hasOverrides, isFalse);
      final clamped = const AiGenerationConfig(typingSpeedCps: 9999).normalized();
      expect(clamped.typingSpeedCps, 1000);
      final decoded = AiGenerationConfig.fromMap(clamped.toMap());
      expect(decoded.typingSpeedCps, 1000);

      final settings = SettingsService();
      expect(await settings.getTypingSpeedCps(), 600);
      await settings.saveTypingSpeedCps(10);
      expect(await settings.getTypingSpeedCps(), 100);
      await settings.saveTypingSpeedCps(2000);
      expect(await settings.getTypingSpeedCps(), 1000);
      await settings.saveTypingSpeedCps(750);
      expect(await settings.getTypingSpeedCps(), 750);
    });
  });

  group('AiControlsSheet typing speed UI', () {
    testWidgets('Chat Mode exposes 3 presets and hides numeric slider', (
      tester,
    ) async {
      AiGenerationConfig? result;
      await tester.pumpWidget(
        buildTestApp(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showAiControlsSheet(
                  context,
                  current: AiGenerationConfig.balanced,
                  isDevMode: false,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('typing-speed-slow')), findsOneWidget);
      expect(find.byKey(const ValueKey('typing-speed-normal')), findsOneWidget);
      expect(find.byKey(const ValueKey('typing-speed-fast')), findsOneWidget);
      expect(find.byKey(const ValueKey('typing-speed-slider')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('typing-speed-fast')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai-controls-apply')));
      await tester.pumpAndSettle();
      expect(result?.typingSpeedCps, 900);
    });

    testWidgets('Dev Mode syncs Slow/Normal/Fast chips directly with [100, 1000] slider', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AiGenerationConfig? result;
      await tester.pumpWidget(
        buildTestApp(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showAiControlsSheet(
                  context,
                  current: AiGenerationConfig.balanced,
                  isDevMode: true,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      Slider readSlider() =>
          tester.widget<Slider>(find.byKey(const ValueKey('typing-speed-slider')));

      expect(readSlider().min, 100.0);
      expect(readSlider().max, 1000.0);
      expect(readSlider().value, 600.0);

      await tester.tap(find.byKey(const ValueKey('typing-speed-slow')));
      await tester.pumpAndSettle();
      expect(readSlider().value, 300.0);

      await tester.tap(find.byKey(const ValueKey('typing-speed-fast')));
      await tester.pumpAndSettle();
      expect(readSlider().value, 900.0);

      await tester.tap(find.byKey(const ValueKey('typing-speed-normal')));
      await tester.pumpAndSettle();
      expect(readSlider().value, 600.0);

      await tester.tap(find.byKey(const ValueKey('typing-speed-slow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai-controls-apply')));
      await tester.pumpAndSettle();
      expect(result?.typingSpeedCps, 300);
    });
  });
}
