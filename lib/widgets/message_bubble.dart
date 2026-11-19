import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smooth_markdown/flutter_smooth_markdown.dart';
import '../models/chat_message.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onEdit;

  const MessageBubble({super.key, required this.message, this.onEdit});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final theme = Theme.of(context);

    final bubbleColor = isUser
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surfaceContainerHighest;

    final markdownStyle = MarkdownStyleSheet.fromTheme(theme).copyWith(
      codeBlockDecoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      codeBlockPadding: const EdgeInsets.only(
        top: 36,
        left: 16,
        right: 16,
        bottom: 16,
      ),
      codeBlockStyle: const TextStyle(
        fontFamily: 'Consolas',
        fontSize: 14,
        color: Color(0xFFD4D4D4),
      ),
    );

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: SmoothMarkdown(
                data: message.content,
                useEnhancedComponents: true,
                styleSheet: markdownStyle,
              ),
            ),

            // Thanh công cụ dưới tin nhắn User
            if (isUser)
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.copy, size: 16),
                      tooltip: 'Sao chép',
                      color: theme.colorScheme.onSurfaceVariant,
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: message.content));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Đã sao chép'),
                              duration: Duration(seconds: 1)),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, size: 16),
                      tooltip: 'Chỉnh sửa',
                      color: theme.colorScheme.onSurfaceVariant,
                      visualDensity: VisualDensity.compact,
                      onPressed: onEdit,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
