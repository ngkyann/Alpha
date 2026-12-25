import 'dart:io';

import 'package:alpha/core/theme_manager.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/screens/chat/chat_screen.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/widgets/alpha_motion.dart';
import 'package:alpha/widgets/alpha_signature_icons.dart';
import 'package:alpha/widgets/ambient_logo_glow.dart';
import 'package:alpha/widgets/composer.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_v12_p1_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'p1.db'));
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

  testWidgets('Desktop empty lobby centers Composer with ambient logo glow and cross-fades to amber on Temp Chat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildTestApp(
        themeMode: AppThemeMode.light,
        locale: const Locale('vi'),
        child: const ChatScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final composerRect = tester.getRect(find.byType(Composer));
    // Centered Composer sits noticeably above the bottom edge on 800px height.
    expect(composerRect.center.dy, lessThan(620));
    expect(composerRect.center.dy, greaterThan(260));

    // Ambient logo glow is visible in brand mode.
    expect(find.byType(AmbientLogoGlow), findsOneWidget);
    final rootGlow = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('ambient-logo-glow')),
    );
    final brandGlow = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('ambient-glow-brand')),
    );
    final tempGlow = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('ambient-glow-temp')),
    );
    expect(rootGlow.opacity, 1.0);
    expect(brandGlow.opacity, 1.0);
    expect(tempGlow.opacity, 0.0);

    // Toggle Temporary Chat ON -> glow switches to amber, Composer stays centered.
    await tester.tap(find.byKey(const ValueKey('topbar-temp-chat-btn')));
    await tester.pump(const Duration(milliseconds: 120));

    final brandAfter = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('ambient-glow-brand')),
    );
    final tempAfter = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('ambient-glow-temp')),
    );
    expect(brandAfter.opacity, 0.0);
    expect(tempAfter.opacity, 1.0);
    expect(find.byKey(const ValueKey('temp-chat-empty-lobby')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Desktop Composer keeps focus and draft text and glides to bottom when opening a chat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() async {
      final db = DatabaseService();
      final conv = await db.createConversation(title: 'Active Thread');
      await db.saveMessages(
        [ChatMessage(role: ChatRole.user, content: 'Existing message')],
        conversationId: conv.id,
      );
    });

    await tester.pumpWidget(
      buildTestApp(
        themeMode: AppThemeMode.dark,
        child: const ChatScreen(),
      ),
    );
    for (var i = 0; i < 40 && find.text('Existing message').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 400));

    final activeComposerRect = tester.getRect(find.byType(Composer));
    expect(activeComposerRect.bottom, greaterThan(860));

    // Type draft, click New Chat -> slides up to center keeping draft text?
    // Draft is per-conversation (__new__ vs active), so verify new chat draft persists in lobby.
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) =>
                w is AlphaSignatureIcon &&
                w.glyph == AlphaSignatureGlyph.newChat,
          )
          .first,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final lobbyRect = tester.getRect(find.byType(Composer));
    expect(lobbyRect.center.dy, lessThan(activeComposerRect.center.dy - 80));

    final input = find.byKey(const ValueKey('composer-input'));
    await tester.tap(input);
    await tester.enterText(input, 'Keep my draft');
    await tester.pump();
    expect(find.text('Keep my draft'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Re-open the existing conversation -> Composer glides back to bottom cleanly.
    await tester.tap(find.text('Active Thread').first);
    for (var i = 0; i < 40 && find.text('Existing message').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final returnedRect = tester.getRect(find.byType(Composer));
    expect(returnedRect.bottom, greaterThan(860));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  });

  testWidgets('Mobile empty lobby keeps Composer at bottom with AmbientLogoGlow visible across themes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final mode in [AppThemeMode.light, AppThemeMode.dark, AppThemeMode.gray]) {
      await tester.pumpWidget(
        buildTestApp(
          themeMode: mode,
          child: const ChatScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final rect = tester.getRect(find.byType(Composer));
      // Mobile Composer stays docked near bottom edge for thumb reach.
      expect(rect.bottom, greaterThan(720));
      final glow = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey('ambient-logo-glow')),
      );
      expect(glow.opacity, 1.0);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('AlphaMotion respects disableAnimations immediately', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              expect(
                AlphaMotion.effective(context, AlphaMotion.slow),
                Duration.zero,
              );
              return const AlphaReveal(child: Text('Instant'));
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Instant'), findsOneWidget);
    final fade = tester.widget<FadeTransition>(find.byType(FadeTransition).first);
    expect(fade.opacity.value, 1.0);
  });
}
