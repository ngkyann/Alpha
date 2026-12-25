import 'dart:convert';

import 'package:alpha/core/responsive.dart';
import 'package:alpha/models/attachment.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/screens/chat/widgets/chat_message_list.dart';
import 'package:alpha/widgets/attachment_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  // 1x1 transparent PNG
  final tinyPngBase64 = base64Encode(const <int>[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
    0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
    0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
    0x42, 0x60, 0x82,
  ]);

  testWidgets(
    'User image-only and file-only attachments hug the right edge on Desktop',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      final messages = [
        ChatMessage(
          id: 'u_img',
          role: ChatRole.user,
          content: '',
          attachments: [
            Attachment(
              id: 'a_img',
              name: 'logo.png',
              path: '',
              type: AttachmentType.image,
              size: 1200,
              mimeType: 'image/png',
              inlineData: tinyPngBase64,
            ),
          ],
        ),
        ChatMessage(
          id: 'u_file',
          role: ChatRole.user,
          content: '',
          attachments: const [
            Attachment(
              id: 'a_file',
              name: 'notes.pdf',
              path: '',
              type: AttachmentType.document,
              size: 4096,
              mimeType: 'application/pdf',
            ),
          ],
        ),
      ];

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: ChatMessageList(
              messages: messages,
              scrollController: scrollController,
              isWaitingFirstChunk: false,
              isSending: false,
              isEditing: false,
              onEditMessage: (_) {},
              onDownloadAttachment: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Reading column maxWidth centered in 1280 -> right edge = (1280 + maxWidth) / 2,
      // minus horizontalMargin (16).
      const expectedRight = (1280 + AppBreakpoints.readingMaxWidth) / 2 - 16.0;
      final previews = find.byType(MessageAttachmentPreview);
      expect(previews, findsNWidgets(2));

      final imgRect = tester.getRect(previews.at(0));
      final fileRect = tester.getRect(previews.at(1));

      // Verify both previews shrink-wrap tightly (not stretched to 650px) and align right.
      expect(imgRect.right, closeTo(expectedRight, 2.0));
      expect(imgRect.width, lessThan(300));
      expect(fileRect.right, closeTo(expectedRight, 2.0));
      expect(fileRect.width, lessThan(300));

      // Verify the Download button under the image is also right-aligned (not centered/left).
      final downloadBtn = tester.getRect(find.text('Download').first);
      expect(downloadBtn.right, closeTo(expectedRight, 20.0));
      expect(tester.takeException(), isNull);
    },
  );
}
