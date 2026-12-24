import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/prompt_version_engine.dart';
import 'package:alpha/widgets/ab_comparison_dialog.dart';
import 'package:alpha/widgets/message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  testWidgets(
    'FR-4.1: Mobile hides bottom action bar, supports long-press menu; Desktop keeps action buttons & clickable model badge',
    (tester) async {
      var modelTapped = false;
      var edited = false;

      // Mobile (360x780)
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: MessageBubble(
              message: ChatMessage(
                id: 'u1',
                role: ChatRole.user,
                content: 'Tap or long press me',
              ),
              onEdit: () => edited = true,
              onBranch: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Action bar must be hidden on compact mobile.
      expect(find.byKey(const ValueKey('desktop-bubble-actions')), findsNothing);

      // Long press opens bottom sheet menu -> Edit works.
      await tester.longPress(find.text('Tap or long press me'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bubble-menu-edit')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('bubble-menu-edit')));
      await tester.pumpAndSettle();
      expect(edited, isTrue);

      // Desktop (1280x800) assistant bubble keeps visible actions + clickable model badge.
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: MessageBubble(
              message: ChatMessage(
                id: 'a1',
                role: ChatRole.assistant,
                content: 'Hello from Gemini',
                modelLabel: 'Google Gemini • gemini-2.5-flash',
              ),
              onChangeModel: () => modelTapped = true,
              onRegenerate: () {},
              onBranch: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('desktop-bubble-actions')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('assistant-model-badge')));
      await tester.pumpAndSettle();
      expect(modelTapped, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FR-4.2 & 4.4: Inline prompt editor picks model & version switcher pill flips 1/2 <-> 2/2',
    (tester) async {
      String? submittedText;
      InlineModelOption? submittedModel;
      int? switchedVersion;

      const options = [
        InlineModelOption(
          key: 'google::gemini-2.5-flash',
          label: 'Gemini 2.5 Flash',
          modelId: 'gemini-2.5-flash',
          providerId: 'google',
        ),
      ];

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Column(
              children: [
                MessageBubble(
                  message: ChatMessage(
                    id: 'u1',
                    role: ChatRole.user,
                    content: '1+1=?',
                    versionGroupId: 'vg_1',
                    versionIndex: 2,
                  ),
                  isInlineEditing: true,
                  inlineModelOptions: options,
                  onSubmitInlineEdit: (txt, model) {
                    submittedText = txt;
                    submittedModel = model;
                  },
                  onCancelInlineEdit: () {},
                ),
                MessageBubble(
                  message: ChatMessage(
                    id: 'u2',
                    role: ChatRole.user,
                    content: '2+2=?',
                    versionGroupId: 'vg_1',
                    versionIndex: 2,
                  ),
                  versionMeta: const PromptVersionMeta(
                    groupId: 'vg_1',
                    activeVersionIndex: 2,
                    totalVersions: 2,
                    availableIndices: [1, 2],
                  ),
                  onSelectVersion: (v) => switchedVersion = v,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Inline edit submits updated text + selected model.
      await tester.enterText(
        find.byKey(const ValueKey('inline-prompt-textfield')),
        '3+3=?',
      );
      await tester.tap(find.byKey(const ValueKey('inline-edit-model-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gemini 2.5 Flash').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('inline-edit-submit')));
      await tester.pumpAndSettle();

      expect(submittedText, '3+3=?');
      expect(submittedModel?.modelId, 'gemini-2.5-flash');

      // Version switcher "< 2/2 >" navigates back to version 1.
      expect(find.text('2/2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('prompt-version-prev')));
      await tester.pumpAndSettle();
      expect(switchedVersion, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FR-4.5: AbComparisonDialog supports Side-by-Side, Diff, and scope toggles without overflow',
    (tester) async {
      final allMessages = [
        ChatMessage(
          id: 'a1',
          role: ChatRole.user,
          content: '1+1=?',
          versionGroupId: 'vg_a1',
          versionIndex: 1,
          isActiveVersion: false,
          branchParentVersionId: 'vg_a1',
        ),
        ChatMessage(
          id: 'ra1',
          parentId: 'a1',
          role: ChatRole.assistant,
          content: '2',
          versionGroupId: 'vg_a1',
          versionIndex: 1,
          isActiveVersion: false,
          branchParentVersionId: 'a1',
        ),
        ChatMessage(
          id: 'a2',
          role: ChatRole.user,
          content: '2+2=?',
          versionGroupId: 'vg_a1',
          versionIndex: 2,
          isActiveVersion: true,
          branchParentVersionId: 'vg_a1',
        ),
        ChatMessage(
          id: 'ra2',
          parentId: 'a2',
          role: ChatRole.assistant,
          content: '4',
          versionGroupId: 'vg_a1',
          versionIndex: 2,
          isActiveVersion: true,
          branchParentVersionId: 'a2',
        ),
      ];

      int? activated;
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: AbComparisonDialog(
              allMessages: allMessages,
              onActivateVersion: (_, v) => activated = v,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Side-by-Side'), findsOneWidget);
      expect(find.text('Diff'), findsOneWidget);
      expect(find.text('1+1=?'), findsOneWidget);
      expect(find.text('2+2=?'), findsOneWidget);

      await tester.tap(find.text('Diff'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 Prompt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use Version').first);
      await tester.pumpAndSettle();

      expect(activated, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
