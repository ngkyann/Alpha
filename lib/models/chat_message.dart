import 'package:uuid/uuid.dart';

import 'attachment.dart';

enum ChatRole { user, assistant }

class ChatMessage {
  final String id;
  final String? parentId;
  final ChatRole role;
  final String content;
  final List<Attachment> attachments;

  ChatMessage({
    String? id,
    this.parentId,
    required this.role,
    required this.content,
    List<Attachment> attachments = const [],
  }) : id = id ?? const Uuid().v4(),
       attachments = List.unmodifiable(attachments);

  ChatMessage copyWith({
    String? content,
    String? parentId,
    List<Attachment>? attachments,
    bool clearParentId = false,
    bool clearAttachments = false,
  }) {
    return ChatMessage(
      id: id,
      parentId: clearParentId ? null : parentId ?? this.parentId,
      role: role,
      content: content ?? this.content,
      attachments: clearAttachments
          ? const []
          : attachments ?? this.attachments,
    );
  }

  bool get hasAttachments => attachments.isNotEmpty;
}
