import 'package:flutter/material.dart';

import '../models/chat_message.dart';
import '../services/ai_exceptions.dart';
import '../services/prompt_version_engine.dart';

enum _AbCompareMode { simultaneous, diff }

enum _AbCompareScope { singlePrompt, fullThread }

/// Unified A/B comparison dialog supporting:
/// - **Simultaneous mode**: compare full threads (`1/2 A + B` vs `2/2 A + B`)
///   or a single turn side-by-side.
/// - **Diff mode**: highlight word-level additions/removals between versions.
class AbComparisonDialog extends StatefulWidget {
  final List<ChatMessage> allMessages;
  final void Function(String groupId, int versionIndex)? onActivateVersion;

  const AbComparisonDialog({
    super.key,
    required this.allMessages,
    this.onActivateVersion,
  });

  @override
  State<AbComparisonDialog> createState() => _AbComparisonDialogState();
}

class _AbComparisonDialogState extends State<AbComparisonDialog> {
  late final List<String> _groupIds;
  String? _selectedGroupId;
  int _leftVersion = 1;
  int _rightVersion = 2;
  _AbCompareMode _mode = _AbCompareMode.simultaneous;
  _AbCompareScope _scope = _AbCompareScope.fullThread;

  @override
  void initState() {
    super.initState();
    _groupIds = PromptVersionEngine.listVersionedGroupIds(widget.allMessages);
    if (_groupIds.isNotEmpty) {
      _selectedGroupId = _groupIds.first;
      _syncVersionsForGroup(_selectedGroupId!);
    }
  }

  List<int> _versionsForGroup(String groupId) {
    final indices = widget.allMessages
        .where(
          (m) =>
              m.versionGroupId == groupId &&
              m.role == ChatRole.user &&
              (m.branchParentVersionId == null ||
                  m.branchParentVersionId == groupId),
        )
        .map((m) => m.versionIndex)
        .toSet()
        .toList()
      ..sort();
    if (indices.isNotEmpty) return indices;
    final fallback = widget.allMessages
        .where((m) => m.versionGroupId == groupId && m.role == ChatRole.user)
        .map((m) => m.versionIndex)
        .toSet()
        .toList()
      ..sort();
    return fallback;
  }

  void _syncVersionsForGroup(String groupId) {
    final versions = _versionsForGroup(groupId);
    if (versions.isEmpty) return;
    _leftVersion = versions.first;
    _rightVersion = versions.length > 1 ? versions.last : versions.first;
  }

  String _groupLabel(String groupId, int idx, bool isVi) {
    final sample = widget.allMessages.firstWhere(
      (m) => m.versionGroupId == groupId && m.role == ChatRole.user,
      orElse: () => ChatMessage(role: ChatRole.user, content: ''),
    );
    final preview = sample.content.trim().replaceAll('\n', ' ');
    final short = preview.length > 26 ? '${preview.substring(0, 26)}…' : preview;
    final prefix = isVi ? 'Prompt #${idx + 1}' : 'Prompt #${idx + 1}';
    return short.isEmpty ? prefix : '$prefix: $short';
  }

  String _displayContent(ChatMessage msg, bool isVi) {
    final err = AiErrorPayload.tryParse(msg.content);
    if (err != null) return err.title(isVi: isVi);
    return msg.content;
  }

  Widget _buildDiffText(
    BuildContext context,
    List<DiffToken> tokens,
    bool isRight,
  ) {
    final colors = Theme.of(context).colorScheme;
    final addBg = Colors.green.withValues(alpha: 0.25);
    final removeBg = colors.error.withValues(alpha: 0.22);

    return SelectableText.rich(
      TextSpan(
        children: [
          for (final token in tokens)
            TextSpan(
              text: token.text,
              style: TextStyle(
                backgroundColor: switch (token.kind) {
                  DiffTokenKind.equal => null,
                  DiffTokenKind.added => isRight ? addBg : null,
                  DiffTokenKind.removed => !isRight ? removeBg : null,
                },
                decoration: token.kind == DiffTokenKind.removed && !isRight
                    ? TextDecoration.lineThrough
                    : null,
                fontWeight: token.kind == DiffTokenKind.equal
                    ? FontWeight.normal
                    : FontWeight.w600,
              ),
            ),
        ],
      ),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
    );
  }

  Widget _buildThreadColumn(
    BuildContext context, {
    required String header,
    required List<ChatMessage> messages,
    required bool isVi,
    required VoidCallback? onUse,
    List<DiffToken>? diffTokens,
    bool isRight = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  header,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
              if (onUse != null)
                TextButton(
                  onPressed: onUse,
                  child: Text(isVi ? 'Chọn bản này' : 'Use Version'),
                ),
            ],
          ),
          const Divider(height: 10),
          if (diffTokens != null)
            _buildDiffText(context, diffTokens, isRight)
          else if (messages.isEmpty)
            Text(
              isVi ? 'Không có tin nhắn.' : 'No messages.',
              style: theme.textTheme.bodySmall,
            )
          else
            for (final msg in messages) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: msg.role == ChatRole.user
                      ? colors.primaryContainer.withValues(alpha: 0.65)
                      : colors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.role == ChatRole.user
                          ? (isVi ? 'Bạn' : 'You')
                          : (msg.modelLabel ?? 'Alpha'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    SelectableText(
                      _displayContent(msg, isVi),
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 720;

    if (_selectedGroupId == null) {
      return AlertDialog(
        title: Text(isVi ? 'So sánh A/B' : 'A/B Comparison'),
        content: Text(
          isVi
              ? 'Chưa có phiên bản prompt nào để so sánh.'
              : 'No prompt versions available to compare yet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isVi ? 'Đóng' : 'Close'),
          ),
        ],
      );
    }

    final gid = _selectedGroupId!;
    final versions = _versionsForGroup(gid);
    final total = versions.length;

    final leftMessages = _scope == _AbCompareScope.fullThread
        ? PromptVersionEngine.threadForVersion(
            widget.allMessages,
            groupId: gid,
            versionIndex: _leftVersion,
          )
        : PromptVersionEngine.singlePromptTurnForVersion(
            widget.allMessages,
            groupId: gid,
            versionIndex: _leftVersion,
          );
    final rightMessages = _scope == _AbCompareScope.fullThread
        ? PromptVersionEngine.threadForVersion(
            widget.allMessages,
            groupId: gid,
            versionIndex: _rightVersion,
          )
        : PromptVersionEngine.singlePromptTurnForVersion(
            widget.allMessages,
            groupId: gid,
            versionIndex: _rightVersion,
          );

    String serializeThread(List<ChatMessage> list) => list
        .map(
          (m) =>
              '${m.role == ChatRole.user ? (isVi ? 'Bạn' : 'You') : 'AI'}: ${_displayContent(m, isVi)}',
        )
        .join('\n\n');

    final diff = _mode == _AbCompareMode.diff
        ? PromptVersionEngine.computeWordDiff(
            serializeThread(leftMessages),
            serializeThread(rightMessages),
          )
        : null;

    final leftColumn = _buildThreadColumn(
      context,
      header: '$_leftVersion/$total',
      messages: leftMessages,
      isVi: isVi,
      diffTokens: diff?.left,
      isRight: false,
      onUse: widget.onActivateVersion == null
          ? null
          : () {
              widget.onActivateVersion!(gid, _leftVersion);
              Navigator.pop(context);
            },
    );
    final rightColumn = _buildThreadColumn(
      context,
      header: '$_rightVersion/$total',
      messages: rightMessages,
      isVi: isVi,
      diffTokens: diff?.right,
      isRight: true,
      onUse: widget.onActivateVersion == null
          ? null
          : () {
              widget.onActivateVersion!(gid, _rightVersion);
              Navigator.pop(context);
            },
    );

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 740),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.compare_arrows_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isVi ? 'So sánh phiên bản A/B' : 'A/B Version Compare',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isVi ? 'Đóng' : 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<_AbCompareMode>(
                    segments: [
                      ButtonSegment(
                        value: _AbCompareMode.simultaneous,
                        label: Text(
                          isVi ? 'So sánh đồng thời' : 'Side-by-Side',
                        ),
                      ),
                      ButtonSegment(
                        value: _AbCompareMode.diff,
                        label: Text(
                          isVi ? 'So sánh khác biệt' : 'Diff',
                        ),
                      ),
                    ],
                    selected: {_mode},
                    showSelectedIcon: false,
                    onSelectionChanged: (sel) =>
                        setState(() => _mode = sel.first),
                  ),
                  SegmentedButton<_AbCompareScope>(
                    segments: [
                      ButtonSegment(
                        value: _AbCompareScope.singlePrompt,
                        label: Text(isVi ? '1 prompt' : '1 Prompt'),
                      ),
                      ButtonSegment(
                        value: _AbCompareScope.fullThread,
                        label: Text(isVi ? 'Toàn bộ luồng' : 'Full Thread'),
                      ),
                    ],
                    selected: {_scope},
                    showSelectedIcon: false,
                    onSelectionChanged: (sel) =>
                        setState(() => _scope = sel.first),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_groupIds.length > 1)
                    DropdownButton<String>(
                      value: gid,
                      items: [
                        for (var i = 0; i < _groupIds.length; i++)
                          DropdownMenuItem(
                            value: _groupIds[i],
                            child: Text(_groupLabel(_groupIds[i], i, isVi)),
                          ),
                      ],
                      onChanged: (next) {
                        if (next == null) return;
                        setState(() {
                          _selectedGroupId = next;
                          _syncVersionsForGroup(next);
                        });
                      },
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('A: ', style: theme.textTheme.labelMedium),
                      DropdownButton<int>(
                        value: _leftVersion,
                        items: [
                          for (final v in versions)
                            DropdownMenuItem(
                              value: v,
                              child: Text('$v/$total'),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _leftVersion = v);
                        },
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('B: ', style: theme.textTheme.labelMedium),
                      DropdownButton<int>(
                        value: _rightVersion,
                        items: [
                          for (final v in versions)
                            DropdownMenuItem(
                              value: v,
                              child: Text('$v/$total'),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _rightVersion = v);
                        },
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: SingleChildScrollView(
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: leftColumn),
                            const SizedBox(width: 12),
                            Expanded(child: rightColumn),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            leftColumn,
                            const SizedBox(height: 10),
                            rightColumn,
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
