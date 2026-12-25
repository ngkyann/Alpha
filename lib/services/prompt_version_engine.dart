import 'package:uuid/uuid.dart';

import '../models/chat_message.dart';

/// Metadata describing a versioned prompt group (`< 1/2 >`).
class PromptVersionMeta {
  final String groupId;
  final int activeVersionIndex;
  final int totalVersions;
  final List<int> availableIndices;

  const PromptVersionMeta({
    required this.groupId,
    required this.activeVersionIndex,
    required this.totalVersions,
    required this.availableIndices,
  });
}

/// Result returned when creating a new prompt version inside the same conversation.
class PromptBranchForkResult {
  final String groupId;
  final int newVersionIndex;
  final List<ChatMessage> allMessages;
  final String newPromptMessageId;
  final List<String> downstreamPromptIdsToRegenerate;

  const PromptBranchForkResult({
    required this.groupId,
    required this.newVersionIndex,
    required this.allMessages,
    required this.newPromptMessageId,
    required this.downstreamPromptIdsToRegenerate,
  });
}

/// Diff segment for the "Compare Differences" mode inside the A/B dialog.
enum DiffTokenKind { equal, added, removed }

class DiffToken {
  final String text;
  final DiffTokenKind kind;

  const DiffToken(this.text, this.kind);
}

/// Pure, database-agnostic engine managing in-conversation prompt versions
/// (`1/2`, `2/2`, ...) backed by Phase 1's SQLite v9 version columns.
class PromptVersionEngine {
  PromptVersionEngine._();

  static const Uuid _uuid = Uuid();

  /// Returns only the currently visible thread messages (`isActiveVersion == true`).
  static List<ChatMessage> resolveActiveThread(List<ChatMessage> allMessages) {
    return allMessages
        .where((m) => m.isActiveVersion)
        .toList(growable: false);
  }

  /// True when at least one prompt group in [allMessages] holds multiple versions.
  static bool hasMultipleVersions(List<ChatMessage> allMessages) {
    final counts = <String, Set<int>>{};
    for (final m in allMessages) {
      final gid = m.versionGroupId;
      if (gid == null || gid.isEmpty || m.role != ChatRole.user) continue;
      counts.putIfAbsent(gid, () => <int>{}).add(m.versionIndex);
    }
    return counts.values.any((set) => set.length > 1);
  }

  /// Lists all distinct versioned prompt group IDs with >= 2 user versions,
  /// ordered by appearance.
  static List<String> listVersionedGroupIds(List<ChatMessage> allMessages) {
    final indicesByGroup = <String, Set<int>>{};
    final order = <String>[];
    for (final m in allMessages) {
      final gid = m.versionGroupId;
      if (gid == null || gid.isEmpty || m.role != ChatRole.user) continue;
      if (!indicesByGroup.containsKey(gid)) {
        indicesByGroup[gid] = <int>{};
        order.add(gid);
      }
      indicesByGroup[gid]!.add(m.versionIndex);
    }
    return order
        .where((gid) => (indicesByGroup[gid]?.length ?? 0) > 1)
        .toList(growable: false);
  }

  /// Returns `< active/total >` metadata for a specific root prompt message.
  /// Shared downstream turns cloned with `branchParentVersionId` do not get a
  /// duplicate root `< 1/2 >` badge (switching the root prompt switches them).
  static PromptVersionMeta? metaForMessage(
    List<ChatMessage> allMessages,
    ChatMessage message,
  ) {
    final gid = message.versionGroupId;
    if (gid == null || gid.isEmpty || message.role != ChatRole.user) {
      return null;
    }

    // Only the root edited prompt in the group carries the version switcher pill.
    final rootCandidates = allMessages
        .where(
          (m) =>
              m.versionGroupId == gid &&
              m.role == ChatRole.user &&
              (m.branchParentVersionId == null ||
                  m.branchParentVersionId == gid),
        )
        .toList(growable: false);

    final effectiveSet = rootCandidates.isNotEmpty
        ? rootCandidates
        : allMessages
              .where((m) => m.versionGroupId == gid && m.role == ChatRole.user)
              .toList(growable: false);

    final indices = effectiveSet.map((m) => m.versionIndex).toSet().toList()
      ..sort();
    if (indices.length < 2) return null;

    final isRootPrompt = effectiveSet.any((m) => m.id == message.id);
    if (!isRootPrompt) return null;

    return PromptVersionMeta(
      groupId: gid,
      activeVersionIndex: message.versionIndex,
      totalVersions: indices.length,
      availableIndices: indices,
    );
  }

  /// Creates a new prompt version inside the SAME conversation (`1/2` -> `2/2`):
  /// - When [autoRecall] is `false`: only the edited prompt (and its new reply)
  ///   are versioned; trailing turns remain shared and unchanged.
  /// - When [autoRecall] is `true`: trailing turns are also forked into the new
  ///   version (`2/2`) and returned in [downstreamPromptIdsToRegenerate] so the
  ///   caller re-generates them against the new context while preserving `1/2`.
  static PromptBranchForkResult forkPromptVersion({
    required List<ChatMessage> allMessages,
    required String targetMessageId,
    required ChatMessage editedPrompt,
    required bool autoRecall,
  }) {
    final targetIdx = allMessages.indexWhere((m) => m.id == targetMessageId);
    if (targetIdx < 0) {
      throw ArgumentError.value(
        targetMessageId,
        'targetMessageId',
        'Message not found in conversation.',
      );
    }

    final target = allMessages[targetIdx];
    final existingGroupId = target.versionGroupId;
    final isRootInGroup =
        existingGroupId != null &&
        existingGroupId.isNotEmpty &&
        (target.branchParentVersionId == null ||
            target.branchParentVersionId == existingGroupId);
    final groupId = isRootInGroup ? existingGroupId : 'vg_${target.id}';

    // Find current max versionIndex inside this group.
    var maxVersion = 1;
    for (final m in allMessages) {
      if (m.versionGroupId == groupId && m.versionIndex > maxVersion) {
        maxVersion = m.versionIndex;
      }
    }
    final newVersion = maxVersion + 1;

    // Identify the original assistant response immediately attached to [target].
    final updated = List<ChatMessage>.from(allMessages);
    final oldActiveVersion = isRootInGroup ? target.versionIndex : 1;

    // If this is the first split on [target], tag [target] and its reply as v1.
    // Mark all previously active messages in this group as inactive.
    final downstreamSourceStart = _findTurnEndExclusive(updated, targetIdx);

    for (var i = 0; i < updated.length; i++) {
      final m = updated[i];
      if (m.id == target.id ||
          (m.role == ChatRole.assistant && m.parentId == target.id)) {
        updated[i] = m.copyWith(
          versionGroupId: groupId,
          versionIndex: oldActiveVersion,
          isActiveVersion: false,
          branchParentVersionId: m.role == ChatRole.user
              ? groupId
              : (m.branchParentVersionId ?? target.id),
        );
      } else if (m.versionGroupId == groupId && m.isActiveVersion) {
        updated[i] = m.copyWith(isActiveVersion: false);
      }
    }

    final newPromptId = _uuid.v4();
    final newPrompt = ChatMessage(
      id: newPromptId,
      parentId: target.parentId,
      role: ChatRole.user,
      content: editedPrompt.content,
      attachments: editedPrompt.attachments,
      versionGroupId: groupId,
      versionIndex: newVersion,
      isActiveVersion: true,
      branchParentVersionId: groupId,
    );

    final newBranchItems = <ChatMessage>[newPrompt];
    final downstreamToRegen = <String>[];

    if (autoRecall) {
      // Tag currently-visible trailing turns belonging to this branch flow as
      // belonging to the old version, then clone their user prompts for v[new].
      // Preserve child prompts that already own a separate nested groupId so
      // we never corrupt another group's version ownership.
      var prevIdInNewBranch = newPromptId;
      for (var i = downstreamSourceStart; i < updated.length; i++) {
        final m = updated[i];
        // Skip messages belonging strictly to any inactive sibling branch.
        if (!m.isActiveVersion) {
          continue;
        }
        final belongsToUnversionedFlow = m.versionGroupId == null;
        final belongsToThisFlow = m.versionGroupId == groupId;
        if (!belongsToUnversionedFlow && !belongsToThisFlow) {
          // Stop pulling in messages owned by an unrelated parent/sibling group.
          continue;
        }
        if (belongsToUnversionedFlow) {
          updated[i] = m.copyWith(
            versionGroupId: groupId,
            versionIndex: oldActiveVersion,
            isActiveVersion: false,
            branchParentVersionId: m.role == ChatRole.user
                ? target.id
                : m.parentId,
          );
        } else if (m.versionIndex == oldActiveVersion) {
          updated[i] = m.copyWith(isActiveVersion: false);
        }
        final cur = updated[i];
        if (cur.role == ChatRole.user &&
            cur.versionGroupId == groupId &&
            cur.versionIndex == oldActiveVersion) {
          final clonedId = _uuid.v4();
          final clonedUser = ChatMessage(
            id: clonedId,
            parentId: prevIdInNewBranch,
            role: ChatRole.user,
            content: m.content,
            attachments: m.attachments,
            versionGroupId: groupId,
            versionIndex: newVersion,
            isActiveVersion: true,
            branchParentVersionId: newPromptId,
          );
          newBranchItems.add(clonedUser);
          downstreamToRegen.add(clonedId);
          prevIdInNewBranch = clonedId;
        }
      }
    }

    // Insert the new branch block right after the last item of [target]'s turn
    // (or at the end when autoRecall cloned trailing turns).
    final insertAt = autoRecall
        ? updated.length
        : _findInsertionIndexAfterGroup(updated, groupId, downstreamSourceStart);
    updated.insertAll(insertAt.clamp(0, updated.length), newBranchItems);

    return PromptBranchForkResult(
      groupId: groupId,
      newVersionIndex: newVersion,
      allMessages: updated,
      newPromptMessageId: newPromptId,
      downstreamPromptIdsToRegenerate: downstreamToRegen,
    );
  }

  static int _findTurnEndExclusive(List<ChatMessage> messages, int userIdx) {
    final userId = messages[userIdx].id;
    var end = userIdx + 1;
    while (end < messages.length) {
      final m = messages[end];
      if (m.role == ChatRole.assistant && m.parentId == userId) {
        end++;
      } else {
        break;
      }
    }
    return end;
  }

  static int _findInsertionIndexAfterGroup(
    List<ChatMessage> messages,
    String groupId,
    int fallback,
  ) {
    var last = -1;
    for (var i = 0; i < messages.length; i++) {
      if (messages[i].versionGroupId == groupId) {
        last = i;
      }
    }
    return last >= 0 ? last + 1 : fallback;
  }

  /// Switches the active version of [groupId] to [targetVersionIndex].
  static List<ChatMessage> switchGroupVersion(
    List<ChatMessage> allMessages, {
    required String groupId,
    required int targetVersionIndex,
  }) {
    return allMessages
        .map((m) {
          if (m.versionGroupId != groupId) return m;
          return m.copyWith(isActiveVersion: m.versionIndex == targetVersionIndex);
        })
        .toList(growable: false);
  }

  /// Builds the exact message sequence that would be displayed when [groupId]
  /// is switched to [versionIndex] (used by the A/B Comparison dialog).
  static List<ChatMessage> threadForVersion(
    List<ChatMessage> allMessages, {
    required String groupId,
    required int versionIndex,
  }) {
    final switched = switchGroupVersion(
      allMessages,
      groupId: groupId,
      targetVersionIndex: versionIndex,
    );
    return resolveActiveThread(switched);
  }

  /// Returns only the root prompt + its reply for a specific `(groupId, versionIndex)`.
  static List<ChatMessage> singlePromptTurnForVersion(
    List<ChatMessage> allMessages, {
    required String groupId,
    required int versionIndex,
  }) {
    final rootPrompt = allMessages.where(
      (m) =>
          m.versionGroupId == groupId &&
          m.versionIndex == versionIndex &&
          m.role == ChatRole.user &&
          (m.branchParentVersionId == null || m.branchParentVersionId == groupId),
    );
    if (rootPrompt.isEmpty) {
      return const [];
    }
    final prompt = rootPrompt.first;
    final reply = allMessages.where(
      (m) => m.role == ChatRole.assistant && m.parentId == prompt.id,
    );
    return [prompt, ...reply];
  }

  /// Computes a lightweight token-level diff between [left] and [right] strings
  /// for the "Compare Differences" mode inside the A/B dialog.
  static ({List<DiffToken> left, List<DiffToken> right}) computeWordDiff(
    String left,
    String right,
  ) {
    final tokenRegex = RegExp(r'\S+|\s+');
    final leftTokens = tokenRegex
        .allMatches(left)
        .map((m) => m.group(0)!)
        .toList(growable: false);
    final rightTokens = tokenRegex
        .allMatches(right)
        .map((m) => m.group(0)!)
        .toList(growable: false);

    // Standard LCS dynamic programming bounded cleanly for long AI replies.
    final n = leftTokens.length;
    final m = rightTokens.length;
    if (n * m > 40000) {
      return _lineDiffFallback(left, right);
    }

    final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        if (leftTokens[i] == rightTokens[j]) {
          dp[i][j] = dp[i + 1][j + 1] + 1;
        } else {
          dp[i][j] = dp[i + 1][j] >= dp[i][j + 1]
              ? dp[i + 1][j]
              : dp[i][j + 1];
        }
      }
    }

    final outLeft = <DiffToken>[];
    final outRight = <DiffToken>[];
    var i = 0;
    var j = 0;
    while (i < n && j < m) {
      if (leftTokens[i] == rightTokens[j]) {
        outLeft.add(DiffToken(leftTokens[i], DiffTokenKind.equal));
        outRight.add(DiffToken(rightTokens[j], DiffTokenKind.equal));
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        outLeft.add(DiffToken(leftTokens[i], DiffTokenKind.removed));
        i++;
      } else {
        outRight.add(DiffToken(rightTokens[j], DiffTokenKind.added));
        j++;
      }
    }
    while (i < n) {
      outLeft.add(DiffToken(leftTokens[i++], DiffTokenKind.removed));
    }
    while (j < m) {
      outRight.add(DiffToken(rightTokens[j++], DiffTokenKind.added));
    }
    return (left: outLeft, right: outRight);
  }

  static ({List<DiffToken> left, List<DiffToken> right}) _lineDiffFallback(
    String left,
    String right,
  ) {
    final lLines = left.split('\n');
    final rLines = right.split('\n');
    final n = lLines.length;
    final m = rLines.length;
    if (n * m <= 62500) {
      final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
      for (var i = n - 1; i >= 0; i--) {
        for (var j = m - 1; j >= 0; j--) {
          if (lLines[i] == rLines[j]) {
            dp[i][j] = dp[i + 1][j + 1] + 1;
          } else {
            dp[i][j] = dp[i + 1][j] >= dp[i][j + 1]
                ? dp[i + 1][j]
                : dp[i][j + 1];
          }
        }
      }
      final outLeft = <DiffToken>[];
      final outRight = <DiffToken>[];
      var i = 0;
      var j = 0;
      while (i < n && j < m) {
        if (lLines[i] == rLines[j]) {
          outLeft.add(DiffToken('${lLines[i]}\n', DiffTokenKind.equal));
          outRight.add(DiffToken('${rLines[j]}\n', DiffTokenKind.equal));
          i++;
          j++;
        } else if (dp[i + 1][j] >= dp[i][j + 1]) {
          outLeft.add(DiffToken('${lLines[i++]}\n', DiffTokenKind.removed));
        } else {
          outRight.add(DiffToken('${rLines[j++]}\n', DiffTokenKind.added));
        }
      }
      while (i < n) {
        outLeft.add(DiffToken('${lLines[i++]}\n', DiffTokenKind.removed));
      }
      while (j < m) {
        outRight.add(DiffToken('${rLines[j++]}\n', DiffTokenKind.added));
      }
      return (left: outLeft, right: outRight);
    }

    // Extreme fallback for massive documents: prefix/suffix common trim.
    var prefix = 0;
    while (prefix < n && prefix < m && lLines[prefix] == rLines[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < n - prefix &&
        suffix < m - prefix &&
        lLines[n - 1 - suffix] == rLines[m - 1 - suffix]) {
      suffix++;
    }
    return (
      left: [
        for (var i = 0; i < prefix; i++)
          DiffToken('${lLines[i]}\n', DiffTokenKind.equal),
        for (var i = prefix; i < n - suffix; i++)
          DiffToken('${lLines[i]}\n', DiffTokenKind.removed),
        for (var i = n - suffix; i < n; i++)
          DiffToken('${lLines[i]}\n', DiffTokenKind.equal),
      ],
      right: [
        for (var i = 0; i < prefix; i++)
          DiffToken('${rLines[i]}\n', DiffTokenKind.equal),
        for (var i = prefix; i < m - suffix; i++)
          DiffToken('${rLines[i]}\n', DiffTokenKind.added),
        for (var i = m - suffix; i < m; i++)
          DiffToken('${rLines[i]}\n', DiffTokenKind.equal),
      ],
    );
  }
}
