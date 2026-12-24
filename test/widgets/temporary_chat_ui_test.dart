import 'dart:io';

import 'package:alpha/models/chat_message.dart';
import 'package:alpha/models/conversation.dart';
import 'package:alpha/screens/chat/chat_screen.dart';
import 'package:alpha/screens/chat/widgets/conversation_sidebar.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/widgets/animated_hourglass_icon.dart';
import 'package:alpha/widgets/composer.dart';
import 'package:alpha/widgets/temporary_chat_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    tempDir = await Directory.systemTemp.createTemp('alpha_temp_ui_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'ui.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows file lock.
      }
    }
  });

  testWidgets(
    'TemporaryChatBanner shows amber warning under 3h and disables repeat extend',
    (tester) async {
      final now = DateTime(2026, 12, 23, 12, 0);
      final expiringSoon = Conversation(
        id: 't1',
        title: 'Soon',
        createdAt: now.millisecondsSinceEpoch,
        updatedAt: now.millisecondsSinceEpoch,
        expiresAt: now
            .add(const Duration(hours: 2, minutes: 15))
            .millisecondsSinceEpoch,
      );
      var extended = false;
      var kept = false;

      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('vi'),
          child: Scaffold(
            body: TemporaryChatBanner(
              conversation: expiringSoon,
              isPending: false,
              now: now,
              onExtendOneDay: () => extended = true,
              onConvertPermanent: () => kept = true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Sắp hết hạn'), findsOneWidget);
      expect(find.textContaining('2h 15m'), findsOneWidget);
      final icon = tester.widget<AnimatedHourglassIcon>(
        find.byType(AnimatedHourglassIcon),
      );
      expect(icon.active, isTrue);
      expect(icon.activeColor, TemporaryChatBanner.warningAmber);

      await tester.tap(find.byKey(const ValueKey('temp-chat-extend-btn')));
      await tester.tap(find.byKey(const ValueKey('temp-chat-keep-btn')));
      expect(extended, isTrue);
      expect(kept, isTrue);

      final alreadyExtended = expiringSoon.copyWith(
        lastExtendedAt: now.millisecondsSinceEpoch,
      );
      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('vi'),
          child: Scaffold(
            body: TemporaryChatBanner(
              conversation: alreadyExtended,
              isPending: false,
              now: now,
              onExtendOneDay: () {},
              onConvertPermanent: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Đã gia hạn hôm nay'), findsOneWidget);
      final btn = tester.widget<TextButton>(
        find.byKey(const ValueKey('temp-chat-extend-btn')),
      );
      expect(btn.onPressed, isNull);
    },
  );

  testWidgets(
    'ConversationSidebar no longer hosts new-temp-chat-btn while keeping Temp tab and badges',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime(2026, 12, 23, 12, 0);
      final list = [
        Conversation(
          id: 'perm1',
          title: 'Permanent Note',
          createdAt: now.millisecondsSinceEpoch,
          updatedAt: now.millisecondsSinceEpoch,
        ),
        Conversation(
          id: 'temp_safe',
          title: 'Fresh Temp',
          createdAt: now.millisecondsSinceEpoch,
          updatedAt: now.millisecondsSinceEpoch,
          expiresAt: now.add(const Duration(hours: 20)).millisecondsSinceEpoch,
        ),
        Conversation(
          id: 'temp_warn',
          title: 'Urgent Temp',
          createdAt: now.millisecondsSinceEpoch,
          updatedAt: now.millisecondsSinceEpoch,
          expiresAt: now
              .add(const Duration(hours: 1, minutes: 30))
              .millisecondsSinceEpoch,
        ),
      ];

      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('vi'),
          child: Scaffold(
            body: SizedBox(
              width: 300,
              child: ConversationSidebar(
                conversations: list,
                selectedConversationId: null,
                nowOverride: now,
                onNewChat: () {},
                onSelect: (_) {},
                onRename: (_, _) {},
                onArchive: (_) {},
                onPin: (_) {},
                onDelete: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('new-temp-chat-btn')), findsNothing);
      expect(find.byKey(const ValueKey('temp-badge-temp_safe')), findsOneWidget);
      expect(find.byKey(const ValueKey('temp-badge-temp_warn')), findsOneWidget);

      await tester.tap(find.text('Tạm thời'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Permanent Note'), findsNothing);
      expect(find.text('Fresh Temp'), findsOneWidget);
      expect(find.text('Urgent Temp'), findsOneWidget);
    },
  );

  testWidgets(
    'Desktop ChatScreen TopBar hourglass toggles animated temp lobby and composer styling',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('vi'),
          child: const ChatScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final btn = find.byKey(const ValueKey('topbar-temp-chat-btn'));
      expect(btn, findsOneWidget);
      expect(find.byKey(const ValueKey('new-temp-chat-btn')), findsNothing);

      AnimatedHourglassIcon topIcon() => tester.widget<AnimatedHourglassIcon>(
        find.descendant(of: btn, matching: find.byType(AnimatedHourglassIcon)),
      );
      expect(topIcon().active, isFalse);
      expect(find.byKey(const ValueKey('temp-chat-empty-lobby')), findsNothing);

      // Tap 1 -> ON (sand animates, lobby hero & amber composer appear, no redundant thin banner).
      await tester.tap(btn);
      await tester.pump(const Duration(milliseconds: 150));

      expect(topIcon().active, isTrue);
      expect(find.byKey(const ValueKey('temp-chat-empty-lobby')), findsOneWidget);
      expect(find.byKey(const ValueKey('temp-chat-banner')), findsNothing);
      final composerOn = tester.widget<Composer>(find.byType(Composer));
      expect(composerOn.isTemporaryChat, isTrue);
      expect(tester.takeException(), isNull);

      // Tap 2 -> OFF (hourglass stops, returns to standard lobby).
      await tester.tap(btn);
      await tester.pump(const Duration(milliseconds: 150));

      expect(topIcon().active, isFalse);
      expect(find.byKey(const ValueKey('temp-chat-empty-lobby')), findsNothing);
      final composerOff = tester.widget<Composer>(find.byType(Composer));
      expect(composerOff.isTemporaryChat, isFalse);
    },
  );

  testWidgets(
    'Mobile ChatScreen shows TopBar hourglass in lobby only and hides it inside a conversation',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Case A: empty lobby -> visible and toggleable.
      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('vi'),
          child: const ChatScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const ValueKey('topbar-temp-chat-btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('topbar-temp-chat-btn')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const ValueKey('topbar-temp-chat-btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('temp-chat-empty-lobby')), findsOneWidget);

      // Case B: seed an active conversation -> re-mount ChatScreen -> button hidden inside chat.
      await tester.runAsync(() async {
        final db = DatabaseService();
        final conv = await db.createConversation(title: 'Existing Chat');
        await db.saveMessages(
          [ChatMessage(role: ChatRole.user, content: 'Hello')],
          conversationId: conv.id,
        );
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('vi'),
          child: const ChatScreen(),
        ),
      );
      for (var i = 0;
          i < 40 && find.text('Hello').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Hello'), findsOneWidget);
      expect(find.byKey(const ValueKey('topbar-temp-chat-btn')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );
}
