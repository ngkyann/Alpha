import 'package:alpha/models/chat_message.dart';
import 'package:alpha/screens/chat/widgets/chat_message_list.dart';
import 'package:alpha/widgets/alpha_icons.dart';
import 'package:alpha/widgets/message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  testWidgets('ChatMessageList displays actionable empty state and scroll-to-bottom button', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var openedSettings = false;

    await tester.pumpWidget(
      buildTestApp(
        child: ChatMessageList(
          messages: const [],
          scrollController: controller,
          isWaitingFirstChunk: false,
          isSending: false,
          isEditing: false,
          hasConfiguredApiKey: false,
          onEditMessage: (_) {},
          onDownloadAttachment: (_) async {},
          onOpenSettings: () => openedSettings = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('How can Alpha help you today?'), findsOneWidget);
    await tester.tap(find.text('Add API Key'));
    expect(openedSettings, isTrue);

    var scrolledTapped = false;
    await tester.pumpWidget(
      buildTestApp(
        child: ChatMessageList(
          messages: [
            ChatMessage(role: ChatRole.user, content: 'Hi'),
            ChatMessage(
              role: ChatRole.assistant,
              content: '<think>Step 1</think>\n\nFinal answer here.',
              modelLabel: 'OpenRouter • deepseek-r1:free',
            ),
          ],
          scrollController: controller,
          isWaitingFirstChunk: false,
          isSending: false,
          isEditing: false,
          hasConfiguredApiKey: true,
          showScrollToBottom: true,
          onScrollToBottom: () => scrolledTapped = true,
          onEditMessage: (_) {},
          onRegenerateMessage: (_) {},
          onDownloadAttachment: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OpenRouter • deepseek-r1:free'), findsOneWidget);
    expect(find.text('Reasoning Process'), findsOneWidget);
    expect(find.text('Final answer here.'), findsOneWidget);
    final downBtn = find.byWidgetPredicate(
      (w) => w is AlphaIcon && w.glyph == AlphaIcons.arrowDown,
    );
    expect(downBtn, findsOneWidget);

    await tester.tap(downBtn);
    expect(scrolledTapped, isTrue);

    // Expand thinking disclosure
    await tester.tap(find.text('Reasoning Process'));
    await tester.pumpAndSettle();
    expect(find.text('Step 1'), findsOneWidget);
    expect(find.byType(MessageBubble), findsNWidgets(2));
  });
}
