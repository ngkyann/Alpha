import 'dart:io';

import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/screens/chat/chat_screen.dart';
import 'package:alpha/services/ai_client.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/ai_manager.dart';
import 'package:alpha/services/ai_rotation_manager.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:alpha/widgets/model_selector_sheet.dart';
import 'package:alpha/widgets/web_download_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

class _StubAiClient implements AiClient {
  final String reply;
  _StubAiClient(this.reply);

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) => Stream.value(reply);
}

void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    tempDir = await Directory.systemTemp.createTemp('alpha_p3_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'p3.db'));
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

  testWidgets('Desktop sidebar shows Search/Storage/Module, collapses to 60px Mini Rail, and re-expands via Alpha logo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() async {
      final db = DatabaseService();
      await db.createConversation(title: 'Rail Chat Sample');
    });

    await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    // Expanded sidebar exposes Ctrl+K search next to Alpha, Storage, Module, Settings.
    expect(find.byKey(const ValueKey('sidebar-search-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('sidebar-storage-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('sidebar-module-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('sidebar-settings-btn')), findsOneWidget);

    // Collapse sidebar -> shrinks to ~60px Mini Rail with logo, actions, and settings.
    await tester.tap(find.byKey(const ValueKey('sidebar-collapse-btn')));
    await tester.pumpAndSettle();

    final railRect = tester.getRect(find.byKey(const ValueKey('sidebar-mini-rail')));
    expect(railRect.width, closeTo(60, 1.0));
    expect(find.byKey(const ValueKey('rail-expand-logo-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-new-chat-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-search-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-storage-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-module-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-settings-btn')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Click Alpha logo on rail -> expands full sidebar again cleanly.
    await tester.tap(find.byKey(const ValueKey('rail-expand-logo-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar-search-btn')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
  });

  testWidgets('More menu drops Skills & Auto/Paid key and hides unavailable Branch/Compress/Export', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('chat-more-menu')));
    await tester.pumpAndSettle();

    expect(find.text('Skills'), findsNothing);
    expect(find.text('Auto Key'), findsNothing);
    expect(find.text('Paid Key Only'), findsNothing);
    expect(find.text('Branch Conversation'), findsNothing);
    expect(find.text('Compress Context'), findsNothing);
    expect(find.text('Export JSON'), findsNothing);
    expect(find.text('Chat Bubble'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Native test environment hides TopBar Web Download button.
    expect(find.byKey(const ValueKey('topbar-web-download-btn')), findsNothing);
  });

  testWidgets('WebDownloadButton renders on Web (desktop pill & phone icon) and opens official releases dialog', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildTestApp(
        child: const Scaffold(
          body: WebDownloadButton(
            isCompact: false,
            forceVisibleForTest: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Get App'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('topbar-web-download-btn')));
    await tester.pumpAndSettle();
    expect(find.text('Download Alpha'), findsOneWidget);
    expect(find.text('Windows (.msi / .zip)'), findsOneWidget);
    expect(find.text('Android (.apk)'), findsOneWidget);
    expect(find.text('Linux (.tar.gz)'), findsOneWidget);
    expect(find.textContaining('macOS and iOS'), findsOneWidget);
    expect(find.textContaining('alpha-bet.pages.dev'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    // Compact phone Web displays icon button without label text overflow.
    await tester.pumpWidget(
      buildTestApp(
        child: const Scaffold(
          body: WebDownloadButton(
            isCompact: true,
            forceVisibleForTest: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('topbar-web-download-btn')), findsOneWidget);
    expect(find.text('Get App'), findsNothing);

    // Native hidden check.
    await tester.pumpWidget(
      buildTestApp(
        child: const Scaffold(
          body: WebDownloadButton(
            isCompact: false,
            forceVisibleForTest: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('topbar-web-download-btn')), findsNothing);
  });

  testWidgets('Select AI Model hides key tier on Auto tab and exposes Auto/Free/Paid Only on Manual tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const accounts = [
      ApiKeyAccount(
        id: 'k1',
        providerId: 'google',
        label: 'Gemini Slot 1',
        apiKey: 'AIza-demo-1',
        tierSlot: KeyTierSlot.general,
        priority: 0,
      ),
      ApiKeyAccount(
        id: 'k2',
        providerId: 'google',
        label: 'Gemini Slot 2 Paid',
        apiKey: 'AIza-paid-2',
        tierSlot: KeyTierSlot.paidOnly,
        priority: 1,
      ),
    ];

    ModelSelectionResult? result;
    await tester.pumpWidget(
      buildTestApp(
        child: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await showModelSelectorHub(
                context,
                currentMode: AiMode.auto,
                currentStrategy: RotationStrategy.smartFallback,
                currentTierPreference: KeyTierPreference.autoBySensitivity,
                currentManualModel: 'gemini-2.5-flash',
                currentManualProviderId: 'google',
                accounts: accounts,
                initialModels: const [
                  AvailableAiModel(
                    providerId: 'google',
                    name: 'gemini-2.5-flash',
                    displayName: 'Gemini 2.5 Flash',
                    description: 'Fast multimodal model',
                    category: ModelCategory.textOut,
                    status: ModelStatus.available,
                    methods: ['generateContent'],
                    isFree: true,
                    supportsVision: true,
                  ),
                ],
                isLocalReady: false,
                localInitError: null,
                onRefreshModels: ({bool forceRefresh = false}) async => const [],
                onTestSingleModel: (_, _) async => ModelStatus.available,
              );
            },
            child: const Text('Open Hub'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Hub'));
    await tester.pumpAndSettle();

    // Auto tab hides manual key-tier segmented picker.
    expect(find.byKey(const ValueKey('model-selector-key-tier')), findsNothing);

    // Switch to Manual tab -> 3-level Auto / Free / Paid Only appears.
    await tester.tap(find.text('Manual'));
    await tester.pumpAndSettle();
    final tierPicker = find.byKey(const ValueKey('model-selector-key-tier'));
    expect(tierPicker, findsOneWidget);
    expect(
      find.descendant(of: tierPicker, matching: find.text('Free')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tierPicker, matching: find.text('Paid Only')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: tierPicker, matching: find.text('Paid Only')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(result?.mode, AiMode.manual);
    expect(result?.tierPreference, KeyTierPreference.preferPaid);
    expect(tester.takeException(), isNull);
  });

  test('AiRotationManager Manual mode strictly enforces Paid Only & Free key tiers', () async {
    const slot1Only = [
      ApiKeyAccount(
        id: 'g1',
        providerId: 'google',
        label: 'Free Key',
        apiKey: 'AIza-free',
        tierSlot: KeyTierSlot.general,
        priority: 0,
      ),
    ];

    final paidMissingManager = AiRotationManager(
      accounts: slot1Only,
      mode: AiMode.manual,
      manualProviderId: 'google',
      manualModel: 'gemini-2.5-flash',
      tierPreference: KeyTierPreference.preferPaid,
      clientBuilder: (acc, modelId, {firstChunkTimeout, supportsVision = true}) =>
          _StubAiClient('from-${acc.id}'),
    );

    expect(
      () => paidMissingManager
          .sendStream([ChatMessage(role: ChatRole.user, content: 'hi')])
          .drain<void>(),
      throwsA(isA<AiProviderException>()),
    );

    const bothSlots = [
      ApiKeyAccount(
        id: 'g1',
        providerId: 'google',
        label: 'Slot 1',
        apiKey: 'AIza-1',
        tierSlot: KeyTierSlot.general,
        priority: 0,
      ),
      ApiKeyAccount(
        id: 'g2',
        providerId: 'google',
        label: 'Slot 2 Paid',
        apiKey: 'AIza-paid',
        tierSlot: KeyTierSlot.paidOnly,
        priority: 1,
      ),
    ];

    final paidManager = AiRotationManager(
      accounts: bothSlots,
      mode: AiMode.manual,
      manualProviderId: 'google',
      manualModel: 'gemini-2.5-flash',
      tierPreference: KeyTierPreference.preferPaid,
      clientBuilder: (acc, modelId, {firstChunkTimeout, supportsVision = true}) =>
          _StubAiClient('from-${acc.id}'),
    );
    final paidOut = await paidManager
        .sendStream([ChatMessage(role: ChatRole.user, content: 'hi')])
        .join();
    expect(paidOut, 'from-g2');

    final freeManager = AiRotationManager(
      accounts: bothSlots,
      mode: AiMode.manual,
      manualProviderId: 'google',
      manualModel: 'gemini-2.5-flash',
      tierPreference: KeyTierPreference.preferGeneralFree,
      clientBuilder: (acc, modelId, {firstChunkTimeout, supportsVision = true}) =>
          _StubAiClient('from-${acc.id}'),
    );
    final freeOut = await freeManager
        .sendStream([ChatMessage(role: ChatRole.user, content: 'hi')])
        .join();
    expect(freeOut, 'from-g1');
  });

  testWidgets('Desktop Search sits beside Close Sidebar; Settings/Module/Storage open inline keeping Sidebar visible with 2-stage Settings Hub', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    // Search button sits next to Close Sidebar on the right of the header.
    final alphaRect = tester.getRect(find.text('Alpha').first);
    final searchRect = tester.getRect(
      find.byKey(const ValueKey('sidebar-search-btn')),
    );
    final closeRect = tester.getRect(
      find.byKey(const ValueKey('sidebar-collapse-btn')),
    );
    expect(searchRect.left, greaterThanOrEqualTo(alphaRect.right - 1.0));
    expect(closeRect.left, greaterThanOrEqualTo(searchRect.right - 1.0));

    // Open Settings inline -> Sidebar stays visible; Stage 1 Hub renders first.
    await tester.tap(find.byKey(const ValueKey('sidebar-settings-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar-collapse-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('embedded-settings-pane')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-hub-menu')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-split-detail')), findsNothing);

    // Tap API Keys -> transitions to Stage 2 split detail layout.
    await tester.tap(find.byKey(const ValueKey('settings-nav-keys')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-split-detail')), findsOneWidget);

    // Back button steps back Stage 2 -> Stage 1 Hub.
    await tester.tap(find.byKey(const ValueKey('settings-back-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-hub-menu')), findsOneWidget);

    // Back button again returns cleanly to Chat.
    await tester.tap(find.byKey(const ValueKey('settings-back-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('embedded-settings-pane')), findsNothing);

    // Open Storage inline -> Sidebar stays visible (poll async SQLite load).
    await tester.tap(find.byKey(const ValueKey('sidebar-storage-btn')));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.byKey(const ValueKey('embedded-storage-pane')).evaluate().isNotEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar-collapse-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('embedded-storage-pane')), findsOneWidget);

    // Open Module inline -> Sidebar stays visible (poll async SQLite FFI load).
    await tester.tap(find.byKey(const ValueKey('sidebar-module-btn')));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.byKey(const ValueKey('embedded-module-pane')).evaluate().isNotEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar-collapse-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('embedded-module-pane')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
  });
}
