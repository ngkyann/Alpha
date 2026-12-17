import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../core/responsive.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/attachment.dart';
import '../../../models/chat_message.dart';
import '../../../widgets/message_bubble.dart';

/// Displays the active conversation's messages, centered reading column,
/// floating scroll-to-bottom pill, and an actionable empty welcome state.
class ChatMessageList extends StatelessWidget {
  final List<ChatMessage> messages;
  final ScrollController scrollController;
  final bool isWaitingFirstChunk;
  final bool isSending;
  final bool isEditing;
  final bool hasConfiguredApiKey;
  final bool isLocalReady;
  final bool showScrollToBottom;
  final VoidCallback? onScrollToBottom;
  final ValueChanged<int> onEditMessage;
  final ValueChanged<int>? onRegenerateMessage;
  final ValueChanged<int>? onBranchMessage;
  final ValueChanged<int>? onRecallMessage;
  final String? compressedUpToMessageId;
  final Future<void> Function(Attachment attachment) onDownloadAttachment;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onSwitchToLocal;
  final ValueChanged<String>? onSuggestedPrompt;
  final Map<String, GlobalKey>? messageKeys;
  final Widget? emptyState;

  const ChatMessageList({
    super.key,
    required this.messages,
    required this.scrollController,
    required this.isWaitingFirstChunk,
    required this.isSending,
    required this.isEditing,
    required this.onEditMessage,
    required this.onDownloadAttachment,
    this.hasConfiguredApiKey = true,
    this.isLocalReady = false,
    this.showScrollToBottom = false,
    this.onScrollToBottom,
    this.onRegenerateMessage,
    this.onBranchMessage,
    this.onRecallMessage,
    this.compressedUpToMessageId,
    this.onOpenSettings,
    this.onSwitchToLocal,
    this.onSuggestedPrompt,
    this.messageKeys,
    this.emptyState,
  });

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) {
      return emptyState ?? _buildEmptyState(context);
    }

    return Stack(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.readingMaxWidth,
            ),
            child: ListView.builder(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(vertical: 16),
              itemCount: messages.length + (isWaitingFirstChunk ? 1 : 0),
              itemBuilder: (_, i) {
                if (isWaitingFirstChunk && i == messages.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12, horizontal: 18),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }

                final msg = messages[i];
                final itemKey = messageKeys?[msg.id];
                final isCompressionBoundary =
                    compressedUpToMessageId != null &&
                    msg.id == compressedUpToMessageId;
                final isVi =
                    Localizations.localeOf(context).languageCode == 'vi';
                return RepaintBoundary(
                  key: itemKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MessageBubble(
                        message: msg,
                        onEdit:
                            msg.role == ChatRole.user && !isSending && !isEditing
                            ? () => onEditMessage(i)
                            : null,
                        onRecall:
                            msg.role == ChatRole.user &&
                                !isSending &&
                                onRecallMessage != null
                            ? () => onRecallMessage!(i)
                            : null,
                        onRegenerate:
                            msg.role == ChatRole.assistant &&
                                !isSending &&
                                onRegenerateMessage != null
                            ? () => onRegenerateMessage!(i)
                            : null,
                        onBranch: !isSending && onBranchMessage != null
                            ? () => onBranchMessage!(i)
                            : null,
                        onDownloadAttachment: onDownloadAttachment,
                      ),
                      if (isCompressionBoundary)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              const Expanded(child: Divider()),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                child: Chip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(
                                    Icons.compress_rounded,
                                    size: 14,
                                  ),
                                  label: Text(
                                    isVi
                                        ? 'Đã nén ngữ cảnh tới đây'
                                        : 'Context compressed up to here',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ),
                              const Expanded(child: Divider()),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        if (showScrollToBottom && onScrollToBottom != null)
          Positioned(
            bottom: 12,
            right: 18,
            child: FloatingActionButton.small(
              heroTag: 'scroll_to_bottom_fab',
              tooltip: AppLocalizations.of(context).scrollToBottom,
              onPressed: onScrollToBottom,
              child: const Icon(Icons.arrow_downward_rounded),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(
                  'assets/images/alpha_logo.png',
                  width: 64,
                  height: 64,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => CircleAvatar(
                    radius: 32,
                    backgroundColor: colors.primaryContainer,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 32,
                      color: colors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.emptyWelcomeTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                hasConfiguredApiKey
                    ? l10n.emptyWelcomeSubtitle
                    : l10n.noApiKeysSubtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              if (!hasConfiguredApiKey)
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onOpenSettings != null)
                      FilledButton.icon(
                        onPressed: onOpenSettings,
                        icon: const Icon(Icons.vpn_key_outlined, size: 18),
                        label: Text(l10n.addKeyToStart),
                      ),
                    if (!kIsWeb && isLocalReady && onSwitchToLocal != null)
                      OutlinedButton.icon(
                        onPressed: onSwitchToLocal,
                        icon: const Icon(Icons.memory_rounded, size: 18),
                        label: Text(l10n.useLocalAi),
                      ),
                  ],
                )
              else if (onSuggestedPrompt != null)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 460;
                    final starters = [
                      (
                        icon: Icons.summarize_outlined,
                        text: l10n.suggestedPromptSummarize,
                      ),
                      (
                        icon: Icons.code_rounded,
                        text: l10n.suggestedPromptCode,
                      ),
                      (
                        icon: Icons.lightbulb_outline_rounded,
                        text: l10n.suggestedPromptExplain,
                      ),
                    ];
                    final cards = starters.map((item) {
                      return Material(
                        color: colors.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: colors.outlineVariant.withValues(alpha: 0.5),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onSuggestedPrompt!(item.text),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(item.icon, size: 18, color: colors.primary),
                                const SizedBox(height: 8),
                                Text(
                                  item.text,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w500,
                                    color: colors.onSurface,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(growable: false);

                    if (wide) {
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < cards.length; i++) ...[
                              Expanded(child: cards[i]),
                              if (i < cards.length - 1)
                                const SizedBox(width: 10),
                            ],
                          ],
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < cards.length; i++) ...[
                          cards[i],
                          if (i < cards.length - 1) const SizedBox(height: 8),
                        ],
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
