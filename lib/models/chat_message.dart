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
  final String? versionGroupId;
  final int versionIndex;
  final bool isActiveVersion;
  final String? branchParentVersionId;

  ChatMessage({
    String? id,
    this.parentId,
    required this.role,
    required this.content,
    List<Attachment> attachments = const [],
    this.modelLabel,
    this.versionGroupId,
    this.versionIndex = 1,
    this.isActiveVersion = true,
    this.branchParentVersionId,
  }) : id = id ?? const Uuid().v4(),
       attachments = List.unmodifiable(attachments);

  ChatMessage copyWith({
    String? content,
    String? parentId,
    List<Attachment>? attachments,
    String? modelLabel,
    String? versionGroupId,
    int? versionIndex,
    bool? isActiveVersion,
    String? branchParentVersionId,
    bool clearParentId = false,
    bool clearAttachments = false,
    bool clearModelLabel = false,
    bool clearVersionGroupId = false,
    bool clearBranchParentVersionId = false,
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
      versionGroupId: clearVersionGroupId
          ? null
          : versionGroupId ?? this.versionGroupId,
      versionIndex: versionIndex ?? this.versionIndex,
      isActiveVersion: isActiveVersion ?? this.isActiveVersion,
      branchParentVersionId: clearBranchParentVersionId
          ? null
          : branchParentVersionId ?? this.branchParentVersionId,
    );
  }

  bool get hasAttachments => attachments.isNotEmpty;

  bool get isVersioned =>
      versionGroupId != null && versionGroupId!.trim().isNotEmpty;
}
