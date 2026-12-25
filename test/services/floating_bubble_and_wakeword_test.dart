import 'package:alpha/services/floating_bubble_controller.dart';
import 'package:alpha/services/wake_word_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'FR-8.1: FloatingBubbleController enforces tucked (5s) -> tap1 awake -> tap2 expanded -> collapse',
    () {
      final ctrl = FloatingBubbleController();
      addTearDown(ctrl.dispose);

      expect(ctrl.enabled, isFalse);
      ctrl.configure(enabled: true, autoTuckSeconds: 5);
      expect(ctrl.state, BubbleVisualState.awake);

      // Simulate 5s idle tuck.
      ctrl.forceTuckForTimer();
      expect(ctrl.state, BubbleVisualState.tucked);

      // Tap #1 wakes without opening chat.
      ctrl.handleTap();
      expect(ctrl.state, BubbleVisualState.awake);

      // Tap #2 opens mini chat.
      ctrl.handleTap();
      expect(ctrl.state, BubbleVisualState.expanded);

      // Timer tuck MUST NOT interrupt expanded mini chat.
      ctrl.forceTuckForTimer();
      expect(ctrl.state, BubbleVisualState.expanded);

      // Collapse returns to awake.
      ctrl.collapse();
      expect(ctrl.state, BubbleVisualState.awake);

      // Drag pauses tuck and snaps to left edge.
      ctrl.startDrag();
      ctrl.forceTuckForTimer();
      expect(ctrl.state, BubbleVisualState.awake);
      ctrl.endDrag(snappedEdge: BubbleEdge.left, shouldDismiss: false);
      expect(ctrl.edge, BubbleEdge.left);

      // Calling endDrag when not dragging is ignored (prevents onPanCancel from disturbing state).
      ctrl.forceTuckForTimer();
      expect(ctrl.state, BubbleVisualState.tucked);
      ctrl.endDrag(snappedEdge: BubbleEdge.right, shouldDismiss: false);
      expect(ctrl.state, BubbleVisualState.tucked);

      // Dismiss hides bubble cleanly when dragged onto dismiss zone.
      ctrl.startDrag();
      ctrl.endDrag(snappedEdge: BubbleEdge.left, shouldDismiss: true);
      expect(ctrl.enabled, isFalse);

      // Wake word jumps directly to expanded (bypassing 2-tap sequence).
      ctrl.openFromWakeWord();
      expect(ctrl.enabled, isTrue);
      expect(ctrl.state, BubbleVisualState.expanded);
    },
  );

  test(
    'FR-8.3: WakeWordService validates ASCII English phrases and formats sherpa_onnx keywords.txt',
    () {
      expect(WakeWordService.isValidEnglishPhrase('Hey Alpha'), isTrue);
      expect(WakeWordService.isValidEnglishPhrase('Okay Jarvis'), isTrue);
      expect(WakeWordService.isValidEnglishPhrase('Alpha'), isFalse);
      expect(WakeWordService.isValidEnglishPhrase('Xin chào Alpha'), isFalse);
      expect(WakeWordService.isValidEnglishPhrase('Hey 123'), isFalse);

      final line = WakeWordService.formatKeywordsLine(
        'Hey Alpha',
        bpeTokensMap: const {'HEY': '▁HE Y', 'ALPHA': '▁AL PHA'},
      );
      expect(line, '▁HE Y ▁AL PHA :1.5 #0.25 @Hey Alpha');
      expect(
        WakeWordService.buildKeywordsFileContent('Hey Alpha'),
        endsWith('@Hey Alpha\n'),
      );
      expect(
        () => WakeWordService.formatKeywordsLine('Chào Alpha'),
        throwsFormatException,
      );
    },
  );
}
