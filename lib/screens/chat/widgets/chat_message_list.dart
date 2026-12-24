import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../core/responsive.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/attachment.dart';
import '../../../models/chat_message.dart';
import '../../../services/prompt_version_engine.dart';
import '../../../widgets/animated_hourglass_icon.dart';
import '../../../widgets/message_bubble.dart';

/// Displays the active conversation's messages, centered reading column,
/// floating scroll-to-bottom pill, and an actionable empty welcome state.
class ChatMessageList extends StatelessWidget {
  final List<ChatMessage> messages;
  final ScrollController scrollController;
  final bool isWaitingFirstChunk;
  final bool isSending;
  final bool isEditing;
  final int? editingIndex;
  final List<ChatMessage> allMessages;
  final List<InlineModelOption> inlineModelOptions;
  final String? initialInlineModelKey;
  final void Function(int index, String newText, InlineModelOption? model)?
  onSubmitInlineEdit;
  final VoidCallback? onCancelInlineEdit;
  final void Function(String groupId, int versionIndex)? onSelectVersion;
  final bool isDevMode;
  final bool hasConfiguredApiKey;
  final bool isLocalReady;
  final bool isTemporaryChat;
  final bool showScrollToBottom;
  final VoidCallback? onScrollToBottom;
  final ValueChanged<int> onEditMessage;
  final ValueChanged<int>? onRegenerateMessage;
  final VoidCallback? onChangeModel;
  final ValueChanged<int>? onChangeModelForMessage;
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
    this.editingIndex,
    this.allMessages = const [],
    this.inlineModelOptions = const [],
    this.initialInlineModelKey,
    this.onSubmitInlineEdit,
    this.onCancelInlineEdit,
    this.onSelectVersion,
    required this.onEditMessage,
    required this.onDownloadAttachment,
    this.isDevMode = false,
    this.hasConfiguredApiKey = true,
    this.isLocalReady = false,
    this.isTemporaryChat = false,
    this.showScrollToBottom = false,
    this.onScrollToBottom,
    this.onRegenerateMessage,
    this.onChangeModel,
    this.onChangeModelForMessage,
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

    final hasEmptyTrailingAssistant =
        messages.isNotEmpty &&
        messages.last.role == ChatRole.assistant &&
        messages.last.content.isEmpty;
    final showStandaloneSpinner =
        isWaitingFirstChunk && !hasEmptyTrailingAssistant;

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
              itemCount: messages.length + (showStandaloneSpinner ? 1 : 0),
              itemBuilder: (_, i) {
                if (showStandaloneSpinner && i == messages.length) {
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
                final isAssistantLoading =
                    isSending &&
                    msg.role == ChatRole.assistant &&
                    msg.content.isEmpty &&
                    i == messages.length - 1;
                final versionMeta = allMessages.isNotEmpty
                    ? PromptVersionEngine.metaForMessage(allMessages, msg)
                    : null;
                return RepaintBoundary(
                  key: itemKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MessageBubble(
                        message: msg,
                        isDevMode: isDevMode,
                        isLoading: isAssistantLoading,
                        isInlineEditing: editingIndex == i,
                        inlineModelOptions: inlineModelOptions,
                        initialInlineModelKey: initialInlineModelKey,
                        versionMeta: versionMeta,
                        onSelectVersion: versionMeta != null &&
                                onSelectVersion != null
                            ? (v) => onSelectVersion!(versionMeta.groupId, v)
                            : null,
                        onSubmitInlineEdit: onSubmitInlineEdit != null
                            ? (newText, model) =>
                                  onSubmitInlineEdit!(i, newText, model)
                            : null,
                        onCancelInlineEdit: onCancelInlineEdit,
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
                        onChangeModel:
                            msg.role == ChatRole.assistant && !isSending
                            ? (onChangeModelForMessage != null
                                  ? () => onChangeModelForMessage!(i)
                                  : onChangeModel)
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
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isDark = theme.brightness == Brightness.dark;
    const tempAmber = AnimatedHourglassIcon.defaultActiveAmber;

    if (isTemporaryChat) {
      return Container(
        key: const ValueKey('temp-chat-empty-lobby'),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.35),
            radius: 0.95,
            colors: [
              tempAmber.withValues(alpha: isDark ? 0.14 : 0.09),
              Colors.transparent,
            ],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tempAmber.withValues(alpha: isDark ? 0.2 : 0.12),
                      border: Border.all(
                        color: tempAmber.withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                    ),
                    child: const Center(
                      child: AnimatedHourglassIcon(
                        active: true,
                        size: 36,
                        activeColor: tempAmber,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isVi ? 'Trò chuyện tạm thời' : 'Temporary Chat',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isVi
                        ? 'Cuộc trò chuyện này tự động xóa sau 24 giờ kể từ tin nhắn đầu tiên. Bạn có thể gia hạn mỗi ngày hoặc lưu vĩnh viễn.'
                        : 'This conversation auto-deletes 24 hours after the first message. Extend daily or convert it to permanent anytime.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: tempAmber.withValues(alpha: isDark ? 0.18 : 0.11),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: tempAmber.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      isVi ? '24h • Tự động dọn dẹp' : '24h • Auto-cleans',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFF92400E),
                      ),
                    ),
                  ),
                  if (!hasConfiguredApiKey) ...[
                    const SizedBox(height: 20),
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
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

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
