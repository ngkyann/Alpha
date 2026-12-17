import 'package:alpha/core/responsive.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/screens/chat/widgets/chat_message_list.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/widgets/composer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  test('AppBreakpoints classifies compact, medium, and expanded widths', () {
    expect(AppBreakpoints.ofWidth(375), AppScreenSize.compact);
    expect(AppBreakpoints.ofWidth(768), AppScreenSize.medium);
    expect(AppBreakpoints.ofWidth(1440), AppScreenSize.expanded);
  });

  for (final size in const [
    Size(375, 812),
    Size(768, 1024),
    Size(1440, 900),
  ]) {
    testWidgets(
      'ChatMessageList + Composer render without overflow at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildTestApp(
            child: Column(
              children: [
                Expanded(
                  child: ChatMessageList(
                    messages: [
                      ChatMessage(role: ChatRole.user, content: 'Hello Alpha!'),
                      ChatMessage(
                        role: ChatRole.assistant,
                        content: '```dart\nvoid main() => print("ok");\n```',
                      ),
                    ],
                    scrollController: controller,
                    isWaitingFirstChunk: false,
                    isSending: false,
                    isEditing: false,
                    onEditMessage: (_) {},
                    onDownloadAttachment: (_) async {},
                  ),
                ),
                Composer(onSend: (_) {}),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Composer), findsOneWidget);
        expect(find.text('Hello Alpha!'), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsScreen renders without overflow at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildTestApp(child: const SettingsScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Settings'), findsOneWidget);
      },
    );
  }
}
