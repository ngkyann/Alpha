import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../../../core/responsive.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/attachment.dart';
import '../../../models/chat_message.dart';
import '../../../services/lobby_suggestions_service.dart';
import '../../../services/prompt_version_engine.dart';
import '../../../widgets/alpha_icons.dart';
import '../../../widgets/alpha_motion.dart';
import '../../../widgets/alpha_signature_icons.dart';
import '../../../widgets/animated_hourglass_icon.dart';
import '../../../widgets/lobby_swipe_transition.dart';
import '../../../widgets/message_bubble.dart';

/// Displays the active conversation's messages, centered reading column,
/// floating scroll-to-bottom pill, and an actionable empty welcome state.
class ChatMessageList extends StatelessWidget {
  final String? conversationKey;
  final List<ChatMessage> messages;
  final ScrollController scrollController;
  final bool isWaitingFirstChunk;
  final bool isSending;
  final bool isEditing;
  final int? editingIndex;
  final String? generatingMessageId;
  final List<ChatMessage> allMessages;
  final Map<String, PromptVersionMeta>? versionMetaByMessageId;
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
  final VoidCallback? onUserScrollAway;
  final ValueChanged<int> onEditMessage;
  final ValueChanged<int>? onRegenerateMessage;
  final VoidCallback? onChangeModel;
  final ValueChanged<int>? onChangeModelForMessage;
  final ValueChanged<int>? onBranchMessage;
  final ValueChanged<int>? onRecallMessage;
  final String? compressedUpToMessageId;
  final Future<void> Function(Attachment attachment) onDownloadAttachment;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onAddApiKey;
  final VoidCallback? onSwitchToLocal;
  final ValueChanged<String>? onSuggestedPrompt;
  final Map<String, GlobalKey>? messageKeys;
  final Widget? emptyState;
  final String? greetingTitle;
  final List<LobbySuggestionItem>? lobbySuggestions;
  final VoidCallback? onPullDownOpenLatest;
  final VoidCallback? onPullUpNewChat;

  const ChatMessageList({
    super.key,
    this.conversationKey,
    required this.messages,
    required this.scrollController,
    required this.isWaitingFirstChunk,
    required this.isSending,
    required this.isEditing,
    this.editingIndex,
    this.generatingMessageId,
    this.allMessages = const [],
    this.versionMetaByMessageId,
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
    this.onUserScrollAway,
    this.onRegenerateMessage,
    this.onChangeModel,
    this.onChangeModelForMessage,
    this.onBranchMessage,
    this.onRecallMessage,
    this.compressedUpToMessageId,
    this.onOpenSettings,
    this.onAddApiKey,
    this.onSwitchToLocal,
    this.onSuggestedPrompt,
    this.messageKeys,
    this.emptyState,
    this.greetingTitle,
    this.lobbySuggestions,
    this.onPullDownOpenLatest,
    this.onPullUpNewChat,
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

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final scrollArea = NotificationListener<UserScrollNotification>(
              onNotification: (notification) {
                if (notification.direction == ScrollDirection.forward &&
                    onUserScrollAway != null) {
                  onUserScrollAway!();
                }
                return false;
              },
              child: AlphaReveal(
                key: ValueKey('chat-list-reveal-${conversationKey ?? 'active'}'),
                duration: const Duration(milliseconds: 260),
                beginOffset: const Offset(0, 0.032),
                beginScale: 0.985,
                child: ListView.builder(
                  key: const ValueKey('chat-list-view'),
                  controller: scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 28),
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
                    (generatingMessageId != null
                        ? msg.id == generatingMessageId
                        : i == messages.length - 1);
                final versionMeta = versionMetaByMessageId != null
                    ? versionMetaByMessageId![msg.id]
                    : (allMessages.isNotEmpty
                          ? PromptVersionEngine.metaForMessage(allMessages, msg)
                          : null);
                final isUser = msg.role == ChatRole.user;
                return RepaintBoundary(
                  key: itemKey,
                  child: AlphaReveal(
                    key: ValueKey('reveal-${msg.id}'),
                    duration: AlphaMotion.fast,
                    beginOffset: Offset(isUser ? 0.025 : -0.025, 0.04),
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
                                    avatar: const AlphaSignatureIcon.compress(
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
                  ),
                );
              },
            ),
              ),
            );

    return Stack(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.readingMaxWidth,
            ),
            child: onPullUpNewChat != null
                ? EdgePullAction(
                    enabled: !isSending,
                    pullDown: false,
                    icon: AlphaIcons.add,
                    label: isVi ? 'Chat mới' : 'New chat',
                    onTriggered: onPullUpNewChat!,
                    child: scrollArea,
                  )
                : scrollArea,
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
              child: const AlphaIcon(AlphaIcons.arrowDown),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final content = Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChatLobbyHero(
                isTemporaryChat: isTemporaryChat,
                hasConfiguredApiKey: hasConfiguredApiKey,
                greetingTitle: greetingTitle,
              ),
              const SizedBox(height: 18),
              ChatLobbyActions(
                isTemporaryChat: isTemporaryChat,
                hasConfiguredApiKey: hasConfiguredApiKey,
                isLocalReady: isLocalReady,
                compactPills: false,
                suggestions: lobbySuggestions,
                onOpenSettings: onOpenSettings,
                onAddApiKey: onAddApiKey,
                onSwitchToLocal: onSwitchToLocal,
                onSuggestedPrompt: onSuggestedPrompt,
              ),
            ],
          ),
        ),
      ),
    );
    if (onPullDownOpenLatest == null) return content;
    return EdgePullAction(
      pullDown: true,
      icon: AlphaIcons.history,
      label: isVi ? 'Mở chat gần nhất' : 'Open latest chat',
      onTriggered: onPullDownOpenLatest!,
      child: content,
    );
  }
}

/// Reusable empty-lobby logo, title, and calm subtitle shared by both the
/// Desktop centered-composer layout and the Mobile vertical lobby.
class ChatLobbyHero extends StatelessWidget {
  final bool isTemporaryChat;
  final bool hasConfiguredApiKey;
  final String? greetingTitle;

  const ChatLobbyHero({
    super.key,
    required this.isTemporaryChat,
    required this.hasConfiguredApiKey,
    this.greetingTitle,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isDark = theme.brightness == Brightness.dark;
    const tempAmber = AnimatedHourglassIcon.defaultActiveAmber;

    return AlphaReveal(
      key: ValueKey('lobby-hero-${isTemporaryChat ? "temp" : "normal"}'),
      duration: AlphaMotion.normal,
      beginOffset: const Offset(0, 0.04),
      child: Column(
        key: isTemporaryChat
            ? const ValueKey('temp-chat-empty-lobby')
            : const ValueKey('normal-chat-empty-lobby'),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isTemporaryChat)
            Container(
              width: 68,
              height: 68,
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
                  size: 34,
                  activeColor: tempAmber,
                ),
              ),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                'assets/images/alpha_logo.png',
                width: 60,
                height: 60,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => CircleAvatar(
                  radius: 30,
                  backgroundColor: colors.primaryContainer,
                  child: AlphaSignatureIcon.autoAi(
                    size: 30,
                    color: colors.primary,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            isTemporaryChat
                ? (isVi ? 'Trò chuyện tạm thời' : 'Temporary Chat')
                : ((greetingTitle?.trim().isNotEmpty ?? false)
                      ? greetingTitle!.trim()
                      : l10n.emptyWelcomeTitle),
            key: const ValueKey('lobby-greeting-title'),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Text(
              isTemporaryChat
                  ? (isVi
                        ? 'Tự động xóa sau 24 giờ kể từ tin nhắn đầu tiên. Bạn có thể gia hạn mỗi ngày hoặc lưu vĩnh viễn.'
                        : 'Auto-deletes 24 hours after the first message. Extend daily or convert to permanent anytime.')
                  : (hasConfiguredApiKey
                        ? l10n.emptyWelcomeSubtitle
                        : l10n.noApiKeysSubtitle),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Starter prompts, API-key setup CTAs, and Temporary Chat 24h status pill.
/// Renders sleek compact pills under the centered Desktop composer and full
/// cards on Mobile.
class ChatLobbyActions extends StatelessWidget {
  final bool isTemporaryChat;
  final bool hasConfiguredApiKey;
  final bool isLocalReady;
  final bool compactPills;
  final List<LobbySuggestionItem>? suggestions;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onAddApiKey;
  final VoidCallback? onSwitchToLocal;
  final ValueChanged<String>? onSuggestedPrompt;

  const ChatLobbyActions({
    super.key,
    required this.isTemporaryChat,
    required this.hasConfiguredApiKey,
    required this.isLocalReady,
    this.compactPills = false,
    this.suggestions,
    this.onOpenSettings,
    this.onAddApiKey,
    this.onSwitchToLocal,
    this.onSuggestedPrompt,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isDark = theme.brightness == Brightness.dark;
    const tempAmber = AnimatedHourglassIcon.defaultActiveAmber;

    final items = <Widget>[];

    if (isTemporaryChat) {
      items.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: tempAmber.withValues(alpha: isDark ? 0.18 : 0.11),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tempAmber.withValues(alpha: 0.45)),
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
      );
    }

    if (!hasConfiguredApiKey) {
      items.add(
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            if (onAddApiKey != null || onOpenSettings != null)
              AlphaScaleTap(
                child: FilledButton.icon(
                  key: const ValueKey('lobby-add-api-key-btn'),
                  onPressed: onAddApiKey ?? onOpenSettings,
                  icon: const AlphaSignatureIcon.freeKey(size: 18),
                  label: Text(l10n.addKeyToStart),
                ),
              ),
            if (!kIsWeb && isLocalReady && onSwitchToLocal != null)
              AlphaScaleTap(
                child: OutlinedButton.icon(
                  onPressed: onSwitchToLocal,
                  icon: const AlphaSignatureIcon.localAi(size: 18),
                  label: Text(l10n.useLocalAi),
                ),
              ),
          ],
        ),
      );
    } else if (!isTemporaryChat && onSuggestedPrompt != null) {
      final resolved =
          (suggestions != null && suggestions!.isNotEmpty)
          ? suggestions!.take(3).toList(growable: false)
          : LobbySuggestionsService.pickRandomFromBuiltIn(count: 3);
      final starters = resolved
          .map(
            (s) => (
              icon: s.icon,
              label: s.label(isVi: isVi),
              text: s.prompt(isVi: isVi),
            ),
          )
          .toList(growable: false);

      if (compactPills) {
        items.add(
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final s in starters)
                AlphaScaleTap(
                  child: ActionChip(
                    avatar: AlphaIcon(s.icon, size: 15, color: colors.primary),
                    label: Text(
                      s.label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    backgroundColor: colors.surface.withValues(alpha: 0.78),
                    side: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: 0.75),
                    ),
                    shape: const StadiumBorder(),
                    onPressed: () => onSuggestedPrompt!(s.text),
                  ),
                ),
            ],
          ),
        );
      } else {
        items.add(
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 460;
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
                          AlphaIcon(item.icon, size: 18, color: colors.primary),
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
                        if (i < cards.length - 1) const SizedBox(width: 10),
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
        );
      }
    }

    if (items.isEmpty) return const SizedBox.shrink();

    return AlphaReveal(
      duration: AlphaMotion.normal,
      beginOffset: const Offset(0, 0.06),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
