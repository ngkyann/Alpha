import 'dart:io';

import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/screens/chat/chat_screen.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/services/api_key_pool_service.dart';
import 'package:alpha/services/context_compression_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/settings_service.dart';
import 'package:alpha/widgets/alpha_icons.dart';
import 'package:alpha/widgets/alpha_signature_icons.dart';
import 'package:alpha/widgets/context_compression_dialog.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_m3_ux_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'ux.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows lock.
      }
    }
  });

  testWidgets('Redesigned Settings renders cleanly on 360x780 Mobile without overflow and toggles Auto-Recall', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await ApiKeyPoolService().saveAccounts(const [
      ApiKeyAccount(
        id: 'n1',
        providerId: 'nvidia',
        label: 'NVIDIA Slot 1',
        apiKey: 'nvapi-111',
        tierSlot: KeyTierSlot.general,
        priority: 0,
      ),
      ApiKeyAccount(
        id: 'n2',
        providerId: 'nvidia',
        label: 'NVIDIA Slot 2 Paid',
        apiKey: 'nvapi-paid222',
        tierSlot: KeyTierSlot.paidOnly,
        priority: 1,
      ),
    ]);

    await tester.pumpWidget(buildTestApp(child: const SettingsScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('settings-nav-keys')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-nav-keys')));
    await tester.pumpAndSettle();
    expect(find.text('NVIDIA NIM'), findsOneWidget);
    expect(find.text('NVIDIA Slot 1'), findsOneWidget);
    expect(find.text('NVIDIA Slot 2 Paid'), findsOneWidget);

    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is AlphaIcon && w.glyph == AlphaIcons.back,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-ai')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Auto-Recall'));
    await tester.pumpAndSettle();
    expect(find.text('Auto-Recall'), findsOneWidget);
    expect(find.text('Auto-Branch'), findsOneWidget);
    expect(find.text('How Auto-Recall & Auto-Branch Work'), findsOneWidget);

    await tester.tap(find.text('Auto-Recall'));
    await tester.pumpAndSettle();
    expect(await SettingsService().getAutoRecallEnabled(), isFalse);
    expect(await SettingsService().getAutoBranchEnabled(), isFalse);

    // Toggle Auto-Branch independently -> Version Branching (Branch ON, Recall OFF).
    await tester.ensureVisible(find.text('Auto-Branch'));
    await tester.tap(find.text('Auto-Branch'));
    await tester.pumpAndSettle();
    expect(await SettingsService().getAutoBranchEnabled(), isTrue);
    expect(await SettingsService().getAutoRecallEnabled(), isFalse);

    // Select A/B Testing preset -> turns both Auto-Branch and Auto-Recall ON.
    await tester.ensureVisible(find.text('A/B Testing'));
    await tester.tap(find.text('A/B Testing'));
    await tester.pumpAndSettle();
    expect(await SettingsService().getAutoBranchEnabled(), isTrue);
    expect(await SettingsService().getAutoRecallEnabled(), isTrue);

    // Switch back to Direct Recall -> Branch OFF, Recall ON.
    await tester.ensureVisible(find.text('Direct Recall'));
    await tester.tap(find.text('Direct Recall'));
    await tester.pumpAndSettle();
    expect(await SettingsService().getAutoBranchEnabled(), isFalse);
    expect(await SettingsService().getAutoRecallEnabled(), isTrue);

    // Verify Theme & Data exposes System theme & Text Size controls cleanly.
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is AlphaIcon && w.glyph == AlphaIcons.back,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-theme')));
    await tester.pumpAndSettle();
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Text Size'), findsOneWidget);

    // Also verify Shortcuts & Policies sections render without overflow on 360x780.
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is AlphaIcon && w.glyph == AlphaIcons.back,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-shortcuts')));
    await tester.pumpAndSettle();
    expect(find.text('ATL'), findsNothing);
    expect(find.text('Prompt Shortcuts'), findsOneWidget);
    await tester.ensureVisible(find.text('Keyboard Shortcuts').last);
    await tester.tap(find.text('Keyboard Shortcuts').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Opening Add API Key on 360x780 enforces Slot 1 before Slot 2 without overflow.
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is AlphaIcon && w.glyph == AlphaIcons.back,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-keys')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add API Key'));
    await tester.tap(find.text('Add API Key'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'API Key'),
      'xai-paidonly-demo',
    );
    await tester.ensureVisible(find.text('Slot 2 • Paid Only').last);
    await tester.tap(find.text('Slot 2 • Paid Only').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Slot 1 (Any Key) is required first'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ChatScreen mounts cleanly on 360x780 Phone and 1440x900 Desktop with Prompt Shortcuts', (
    tester,
  ) async {
    await tester.runAsync(() => DatabaseService().database);

    for (final viewport in [const Size(360, 780), const Size(1440, 900)]) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Phase 3: shortcut chips are hidden by default and appear on typing "/".
      expect(find.textContaining('/summarize'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('composer-input')),
        '/',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('/summarize'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('composer-input')), '');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byWidgetPredicate(
            (w) => w is AlphaIcon && w.glyph == AlphaIcons.settings,
          ),
        ),
        findsNothing,
      );

      if (viewport.width >= 850) {
        // Swipe left inside desktop sidebar collapses it cleanly in sync.
        await tester.dragFrom(const Offset(240, 450), const Offset(-200, 0));
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is AlphaSignatureIcon &&
                w.glyph == AlphaSignatureGlyph.sidebarToggle,
          ),
          findsWidgets,
        );

        // Swipe right from left edge reopens it cleanly.
        await tester.dragFrom(const Offset(8, 450), const Offset(200, 0));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('ContextCompressionDialog enforces 10% slider cap and supports Skip/Compress', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ContextCompressionChoice? picked;
    const status = ContextCompressionStatus(
      estimatedTokens: 21000,
      budgetTokens: 24000,
      activeUserPrompts: 30,
      maxKeepPrompts: 3, // 10% of 30
      needsCompressionPrompt: true,
      isDeclined: false,
      hasCompressedContext: false,
    );

    await tester.pumpWidget(
      buildTestApp(
        child: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              picked = await showContextCompressionDialog(
                context,
                status: status,
              );
            },
            child: const Text('Prompt Compress'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Prompt Compress'));
    await tester.pumpAndSettle();

    expect(find.text('3 / 3'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Skip & Keep Chatting'));
    await tester.pumpAndSettle();

    expect(picked?.compress, isFalse);
  });

  testWidgets('A/B Branch Comparison opens from branch strip cleanly on Desktop and Phone', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = DatabaseService();
      final root = await db.createConversation(title: 'DeepSeek Fork Check');
      final u1 = ChatMessage(role: ChatRole.user, content: 'Explain Dart isolate');
      final a1 = ChatMessage(
        role: ChatRole.assistant,
        content: 'Original Main response explaining isolates.',
        modelLabel: 'Gemini Flash',
      );
      await db.saveMessage(u1, conversationId: root.id);
      await db.saveMessage(a1, conversationId: root.id);

      final branch = await db.createConversationBranch(
        source: root,
        upToMessageId: u1.id,
        sourceMessages: [u1, a1],
        branchTitle: 'DeepSeek Fork Check • Branch 1',
        replaceCutoffMessage: u1.copyWith(content: 'Explain Dart isolates concisely'),
      );
      await db.saveMessage(
        ChatMessage(
          role: ChatRole.assistant,
          content: 'Branch 1 concise explanation with Auto-Recall context.',
          modelLabel: 'Claude Haiku',
        ),
        conversationId: branch.id,
      );
    });

    for (final viewport in [const Size(1280, 800), const Size(360, 780)]) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
      for (var i = 0;
          i < 40 &&
              find.byKey(const ValueKey('ab-compare-btn')).evaluate().isEmpty;
          i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      if (viewport.width < 850) {
        final drawerBtn = find.byWidgetPredicate(
          (w) => w is AlphaIcon && w.glyph == AlphaIcons.menu,
        );
        if (drawerBtn.evaluate().isNotEmpty) {
          await tester.tap(drawerBtn.first);
          await tester.pumpAndSettle();
        }
        final sidebarTile = find.descendant(
          of: find.byType(Drawer),
          matching: find.text('DeepSeek Fork Check • Branch 1'),
        );
        await tester.tap(sidebarTile.first);
        await tester.pump();
        for (var i = 0;
            i < 30 && find.byType(Drawer).evaluate().isNotEmpty;
            i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
      } else {
        await tester.tap(find.text('DeepSeek Fork Check • Branch 1').first);
        await tester.pump();
        for (var i = 0;
            i < 30 &&
                find.byKey(const ValueKey('ab-compare-btn')).evaluate().isEmpty;
            i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      // Phase 4: long branch chip strip is replaced by a single A/B button.
      expect(find.text('Main'), findsNothing);
      expect(find.text('Branch 1'), findsNothing);
      expect(find.byKey(const ValueKey('ab-compare-btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ab-compare-btn')));
      await tester.pump();
      for (var i = 0;
          i < 30 && find.text('A/B Branch Comparison').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(find.text('A/B Branch Comparison'), findsOneWidget);
      expect(find.text('Diverges at message #1'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.textContaining(
            'Original Main response explaining isolates.',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.textContaining(
            'Branch 1 concise explanation with Auto-Recall context.',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is AlphaIcon && w.glyph == AlphaIcons.close,
        ),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
