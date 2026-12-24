import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../models/attachment.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../platform/file_bridge.dart';
import 'database_service.dart';

class ConversationImportResult {
  final int importedCount;
  final List<Conversation> conversations;

  const ConversationImportResult({
    required this.importedCount,
    required this.conversations,
  });
}

/// Cross-platform export & import for Alpha conversations (single or full bundle)
/// in `alpha_conversation_export_v2` JSON format (backwards-compatible with v1),
/// preserving branches, prompt versions, temporary-chat TTL, & compression state.
class ConversationJsonService {
  static const String schemaVersion = 'alpha_conversation_export_v2';
  static const int maxImportBytes = 50 * 1024 * 1024; // 50 MB
  static const Uuid _uuid = Uuid();

  final DatabaseService _db;

  ConversationJsonService({DatabaseService? databaseService})
    : _db = databaseService ?? DatabaseService();

  /// Serializes a single conversation and its messages to pretty-printed JSON.
  String encodeSingle({
    required Conversation conversation,
    required List<ChatMessage> messages,
  }) {
    return _encodeBundle([
      _ConversationRecord(conversation: conversation, messages: messages),
    ]);
  }

  /// Exports every conversation (including branches and archived threads) as JSON.
  Future<String> exportAllJson({bool includeArchived = true}) async {
    final conversations = await _db.getConversations(
      includeArchived: includeArchived,
    );
    final records = <_ConversationRecord>[];
    for (final conv in conversations) {
      final msgs = await _db.getMessages(conv.id);
      records.add(_ConversationRecord(conversation: conv, messages: msgs));
    }
    return _encodeBundle(records);
  }

  String _encodeBundle(List<_ConversationRecord> records) {
    final payload = {
      'schema': schemaVersion,
      'appVersion': AppConstants.appVersion,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'conversations': records
          .map(
            (record) => {
              'conversation': record.conversation.toMap(),
              'messages': record.messages
                  .map(
                    (m) => {
                      'id': m.id,
                      'parentId': m.parentId,
                      'role': m.role.name,
                      'content': m.content,
                      'attachments': m.attachments
                          .map((a) => a.toMap())
                          .toList(growable: false),
                      'modelLabel': m.modelLabel,
                      'versionGroupId': m.versionGroupId,
                      'versionIndex': m.versionIndex,
                      'isActiveVersion': m.isActiveVersion,
                      'branchParentVersionId': m.branchParentVersionId,
                    },
                  )
                  .toList(growable: false),
            },
          )
          .toList(growable: false),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Imports single-conversation JSON or bundle JSON safely with fresh non-colliding IDs
  /// while keeping branch links intact inside the imported bundle.
  Future<ConversationImportResult> importFromJsonString(String rawJson) async {
    if (utf8.encode(rawJson).length > maxImportBytes) {
      throw const FormatException(
        'Conversation JSON backup exceeds the 50 MB safety limit.',
      );
    }
    final decoded = jsonDecode(rawJson);
    final List<dynamic> rawEntries;

    if (decoded is Map<String, dynamic>) {
      if (decoded['conversations'] is List) {
        rawEntries = decoded['conversations'] as List<dynamic>;
      } else if (decoded['conversation'] is Map) {
        rawEntries = [decoded];
      } else if (decoded['title'] != null && decoded['messages'] is List) {
        rawEntries = [
          {
            'conversation': decoded,
            'messages': decoded['messages'],
          },
        ];
      } else {
        throw const FormatException('Invalid Alpha conversation JSON format.');
      }
    } else if (decoded is List) {
      rawEntries = decoded;
    } else {
      throw const FormatException('Unsupported JSON root structure.');
    }

    if (rawEntries.isEmpty) {
      throw const FormatException('No conversations found in JSON file.');
    }

    final convIdMap = <String, String>{};
    final prepared = <({Map<String, dynamic> convMap, List<dynamic> rawMsgs})>[];

    for (final item in rawEntries) {
      if (item is! Map) continue;
      final entry = Map<String, dynamic>.from(item);
      final convRaw = entry['conversation'] is Map
          ? Map<String, dynamic>.from(entry['conversation'] as Map)
          : entry;
      final oldId = (convRaw['id'] ?? '').toString().trim();
      final newId = _uuid.v4();
      if (oldId.isNotEmpty) {
        convIdMap[oldId] = newId;
      }
      prepared.add((
        convMap: {...convRaw, '_assignedNewId': newId},
        rawMsgs: (entry['messages'] as List<dynamic>? ?? const []),
      ));
    }

    final imported = <Conversation>[];
    final now = DateTime.now().millisecondsSinceEpoch;

    for (final entry in prepared) {
      final map = entry.convMap;
      final newConvId = map['_assignedNewId'] as String;
      final oldParentConv = (map['parentConversationId'] ?? '').toString().trim();
      final mappedParentConv = oldParentConv.isEmpty
          ? null
          : (convIdMap[oldParentConv] ?? oldParentConv);

      final msgIdMap = <String, String>{};
      final versionGroupMap = <String, String>{};
      final rawMsgMaps = <Map<String, dynamic>>[];
      for (final rawMsg in entry.rawMsgs) {
        if (rawMsg is! Map) continue;
        final m = Map<String, dynamic>.from(rawMsg);
        final oldMsgId = (m['id'] ?? '').toString().trim();
        final newMsgId = _uuid.v4();
        if (oldMsgId.isNotEmpty) {
          msgIdMap[oldMsgId] = newMsgId;
        }
        final oldGroupId = (m['versionGroupId'] ?? '').toString().trim();
        if (oldGroupId.isNotEmpty) {
          versionGroupMap.putIfAbsent(oldGroupId, _uuid.v4);
        }
        m['_assignedMsgId'] = newMsgId;
        rawMsgMaps.add(m);
      }

      final oldBranchMsg = (map['branchedFromMessageId'] ?? '').toString().trim();
      final oldCompressedMsg =
          (map['compressedUpToMessageId'] ?? '').toString().trim();

      final conversation = await _db.createConversation(
        explicitId: newConvId,
        title: (map['title'] ?? 'Imported Chat').toString().trim().isEmpty
            ? 'Imported Chat'
            : map['title'].toString().trim(),
        createdAt: (map['createdAt'] as num?)?.toInt() ?? now,
        updatedAt: (map['updatedAt'] as num?)?.toInt() ?? now,
        isArchived: map['isArchived'] == 1 || map['isArchived'] == true,
        isPinned: map['isPinned'] == 1 || map['isPinned'] == true,
        parentConversationId: mappedParentConv,
        branchedFromMessageId: oldBranchMsg.isEmpty
            ? null
            : (msgIdMap[oldBranchMsg] ?? oldBranchMsg),
        contextSummary: map['contextSummary'] as String?,
        compressedUpToMessageId: oldCompressedMsg.isEmpty
            ? null
            : (msgIdMap[oldCompressedMsg] ?? oldCompressedMsg),
        compressionDeclined:
            map['compressionDeclined'] == 1 ||
            map['compressionDeclined'] == true,
        expiresAt: (map['expiresAt'] as num?)?.toInt(),
        extendedDayCount: (map['extendedDayCount'] as num? ?? 0).toInt(),
        lastExtendedAt: (map['lastExtendedAt'] as num?)?.toInt(),
      );

      final parsedMessages = <ChatMessage>[];
      for (final m in rawMsgMaps) {
        final roleStr = (m['role'] ?? 'user').toString().toLowerCase();
        final role = roleStr == 'assistant'
            ? ChatRole.assistant
            : ChatRole.user;
        final rawParentMsg = (m['parentId'] ?? '').toString().trim();
        final rawGroupId = (m['versionGroupId'] ?? '').toString().trim();
        final rawBranchParent =
            (m['branchParentVersionId'] ?? '').toString().trim();
        final rawActive = m['isActiveVersion'];
        final isActiveVersion = rawActive == null
            ? true
            : (rawActive == true || rawActive == 1);
        final attachments = (m['attachments'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((rawAtt) {
              try {
                return Attachment.fromMap(Map<String, dynamic>.from(rawAtt));
              } catch (_) {
                return null;
              }
            })
            .whereType<Attachment>()
            .toList(growable: false);

        parsedMessages.add(
          ChatMessage(
            id: m['_assignedMsgId'] as String,
            parentId: rawParentMsg.isEmpty
                ? null
                : (msgIdMap[rawParentMsg] ?? rawParentMsg),
            role: role,
            content: (m['content'] ?? '').toString(),
            attachments: attachments,
            modelLabel: m['modelLabel'] as String?,
            versionGroupId: rawGroupId.isEmpty
                ? null
                : (versionGroupMap[rawGroupId] ?? rawGroupId),
            versionIndex: (m['versionIndex'] as num? ?? 1).toInt(),
            isActiveVersion: isActiveVersion,
            branchParentVersionId: rawBranchParent.isEmpty
                ? null
                : (msgIdMap[rawBranchParent] ?? rawBranchParent),
          ),
        );
      }

      if (parsedMessages.isNotEmpty) {
        await _db.saveMessages(
          DatabaseService.normalizeMessageOrder(parsedMessages),
          conversationId: conversation.id,
        );
      }
      imported.add(conversation);
    }

    return ConversationImportResult(
      importedCount: imported.length,
      conversations: imported,
    );
  }

  /// Opens platform save dialog / Web download to write [jsonContent].
  Future<Uri?> saveExportFile({
    required String jsonContent,
    required String fileName,
    String? dialogTitle,
  }) {
    final safeName = fileName.endsWith('.json') ? fileName : '$fileName.json';
    return FilePicker.saveFile(
      fileName: safeName,
      bytes: Uint8List.fromList(utf8.encode(jsonContent)),
      mimeType: 'application/json',
      dialogTitle: dialogTitle,
    );
  }

  /// Picks a `.json` file cross-platform (Web + Android/iOS + Desktop) and imports it.
  Future<ConversationImportResult?> pickAndImportJsonFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null) return null;

    Uint8List? bytes = await file.readAsBytes();
    final filePath = file.path;
    if (bytes.isEmpty && filePath != null && filePath.isNotEmpty) {
      bytes = await FileBridge.readBytes(filePath);
    }
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('Could not read JSON file bytes.');
    }
    if (bytes.length > maxImportBytes) {
      throw const FormatException(
        'Conversation JSON backup exceeds the 50 MB safety limit.',
      );
    }

    final content = utf8.decode(bytes);
    return importFromJsonString(content);
  }
}

class _ConversationRecord {
  final Conversation conversation;
  final List<ChatMessage> messages;

  const _ConversationRecord({
    required this.conversation,
    required this.messages,
  });
}
