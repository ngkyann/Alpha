import 'package:uuid/uuid.dart';

import 'attachment.dart';

enum ChatRole { user, assistant }

class ChatMessage {
  final String id;
  final String? parentId;
  final ChatRole role;
  final String content;
  final List<Attachment> attachments;
  final String? modelLabel;

  ChatMessage({
    String? id,
    this.parentId,
    required this.role,
    required this.content,
    List<Attachment> attachments = const [],
    this.modelLabel,
  }) : id = id ?? const Uuid().v4(),
       attachments = List.unmodifiable(attachments);

  ChatMessage copyWith({
    String? content,
    String? parentId,
    List<Attachment>? attachments,
    String? modelLabel,
    bool clearParentId = false,
    bool clearAttachments = false,
    bool clearModelLabel = false,
  }) {
    return ChatMessage(
      id: id,
      parentId: clearParentId ? null : parentId ?? this.parentId,
      role: role,
      content: content ?? this.content,
      attachments: clearAttachments
          ? const []
          : attachments ?? this.attachments,
      modelLabel: clearModelLabel ? null : modelLabel ?? this.modelLabel,
    );
  }

  bool get hasAttachments => attachments.isNotEmpty;
}
