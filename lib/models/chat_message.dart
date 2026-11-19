import 'package:uuid/uuid.dart';

enum ChatRole { user, assistant }

class ChatMessage {
  final String id;
  final String? parentId;
  final ChatRole role;
  final String content;

  ChatMessage({
    String? id,
    this.parentId,
    required this.role,
    required this.content,
  }) : id = id ?? const Uuid().v4();

  ChatMessage copyWith({String? content, String? parentId}) {
    return ChatMessage(
      id: this.id,
      parentId: parentId ?? this.parentId,
      role: role,
      content: content ?? this.content,
    );
  }
}
