import 'package:alpha/app.dart';
import 'package:alpha/services/floating_bubble_controller.dart';
import 'package:alpha/widgets/floating_chat_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  testWidgets(
    'FloatingChatBubble renders tucked (0.45 opacity), wakes on tap 1, expands on tap 2 without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctrl = FloatingBubbleController();
      addTearDown(ctrl.dispose);
      ctrl.configure(enabled: true, autoTuckSeconds: 5);
      ctrl.forceTuckForTimer();

      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('vi'),
          child: Scaffold(
            body: Stack(
              children: [
                const Center(child: Text('Main App')),
                FloatingChatBubble(controller: ctrl),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tuckedOpacity = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey('floating-bubble-opacity')),
      );
      expect(tuckedOpacity.opacity, closeTo(0.45, 0.01));
      expect(find.byKey(const ValueKey('bubble-mini-chat')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('floating-bubble-head')));
      await tester.pumpAndSettle();
      final awakeOpacity = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey('floating-bubble-opacity')),
      );
      expect(awakeOpacity.opacity, closeTo(1.0, 0.01));
      expect(find.byKey(const ValueKey('bubble-mini-chat')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('floating-bubble-head')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bubble-mini-chat')), findsOneWidget);
      expect(find.text('Alpha nhanh'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('bubble-collapse-btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bubble-mini-chat')), findsNothing);
      expect(find.byKey(const ValueKey('floating-bubble-head')), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final retuckedOpacity = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey('floating-bubble-opacity')),
      );
      expect(retuckedOpacity.opacity, closeTo(0.45, 0.01));
    },
  );

  testWidgets(
    'Alpha root app provides Overlay for FloatingChatBubble tooltips and preserves underlying hit-testing',
    (tester) async {
      await resetTestPreferences();
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctrl = FloatingBubbleController.instance;
      addTearDown(() => ctrl.configure(enabled: false));

      var backgroundClicks = 0;
      await tester.pumpWidget(
        Alpha(
          home: Scaffold(
            body: Center(
              child: ElevatedButton(
                key: const ValueKey('underlying-btn'),
                onPressed: () => backgroundClicks++,
                child: const Text('Click Underlying'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enable bubble inside full Alpha root (above Navigator).
      ctrl.configure(enabled: true, autoTuckSeconds: 5);
      ctrl.forceTuckForTimer();
      await tester.pumpAndSettle();

      // Verify taps pass through the Overlay to the underlying page!
      await tester.tap(find.byKey(const ValueKey('underlying-btn')));
      await tester.pump();
      expect(backgroundClicks, 1);

      // Tap 1 (wake) -> Tap 2 (expand mini chat with IconButton tooltips).
      await tester.tap(find.byKey(const ValueKey('floating-bubble-head')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('floating-bubble-head')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('bubble-mini-chat')), findsOneWidget);
      expect(find.byKey(const ValueKey('bubble-collapse-btn')), findsOneWidget);
    },
  );
}
