import 'package:alpha/models/chat_message.dart';
import 'package:alpha/screens/chat/widgets/chat_message_list.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/widgets/message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  testWidgets(
    'FR-2.3: Error card hides Technical Details in Chat Mode and shows them in Dev Mode',
    (tester) async {
      final payload = AiErrorClassifier.toFriendlyPayload(
        AiErrorClassifier.fromHttpStatus(
          statusCode: 429,
          bodyMessage: 'HTTP 429: {"error":{"code":"rate_limit_exceeded"}}',
        ),
        providerId: 'openai',
        modelId: 'gpt-4o',
      );
      final msg = ChatMessage(
        role: ChatRole.assistant,
        content: payload.encode(),
      );

      var retried = false;
      var changedModel = false;

      // Chat Mode (isDevMode: false) on 360x780 phone -> no overflow, no technical details.
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: MessageBubble(
              message: msg,
              isDevMode: false,
              onRegenerate: () => retried = true,
              onChangeModel: () => changedModel = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('error-response-card')), findsOneWidget);
      expect(find.textContaining('429'), findsOneWidget);
      expect(find.byKey(const ValueKey('error-technical-details')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Retry'));
      await tester.tap(find.text('Change Model'));
      expect(retried, isTrue);
      expect(changedModel, isTrue);

      // Dev Mode (isDevMode: true) on 1280x800 desktop -> collapsible technical details appear.
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: MessageBubble(
              message: msg,
              isDevMode: true,
              onRegenerate: () {},
              onChangeModel: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final detailsTile = find.byKey(const ValueKey('error-technical-details'));
      expect(detailsTile, findsOneWidget);
      await tester.tap(detailsTile);
      await tester.pumpAndSettle();
      expect(find.textContaining('rate_limit_exceeded'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FR-2.1: Empty trailing assistant placeholder shows single inline loading spinner while sending',
    (tester) async {
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      final messages = [
        ChatMessage(id: 'u1', role: ChatRole.user, content: 'Hello Alpha'),
        ChatMessage(
          id: 'a1',
          parentId: 'u1',
          role: ChatRole.assistant,
          content: '',
        ),
      ];

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: ChatMessageList(
              messages: messages,
              scrollController: scrollController,
              isWaitingFirstChunk: true,
              isSending: true,
              isEditing: false,
              onEditMessage: (_) {},
              onDownloadAttachment: (_) async {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Hello Alpha'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('assistant-loading-spinner')),
        findsOneWidget,
      );
      // Exactly one CircularProgressIndicator (no duplicate bottom spinner).
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
