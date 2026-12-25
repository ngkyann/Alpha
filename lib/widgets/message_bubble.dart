import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_highlight/themes/atom-one-light.dart';
import 'package:flutter_smooth_markdown/flutter_smooth_markdown.dart';

import '../core/app_colors.dart';
import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/attachment.dart';
import '../models/chat_message.dart';
import '../services/ai_exceptions.dart';
import '../services/prompt_version_engine.dart';
import 'alpha_icons.dart';
import 'alpha_motion.dart';
import 'alpha_signature_icons.dart';
import 'attachment_preview.dart';

/// Option displayed inside the inline prompt editor's model selector.
class InlineModelOption {
  final String key;
  final String label;
  final String? providerId;
  final String modelId;

  const InlineModelOption({
    required this.key,
    required this.label,
    required this.modelId,
    this.providerId,
  });
}

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isDevMode;
  final bool isLoading;
  final bool isInlineEditing;
  final List<InlineModelOption> inlineModelOptions;
  final String? initialInlineModelKey;
  final PromptVersionMeta? versionMeta;
  final ValueChanged<int>? onSelectVersion;
  final VoidCallback? onEdit;
  final void Function(String newText, InlineModelOption? selectedModel)?
  onSubmitInlineEdit;
  final VoidCallback? onCancelInlineEdit;
  final VoidCallback? onRegenerate;
  final VoidCallback? onChangeModel;
  final VoidCallback? onBranch;
  final VoidCallback? onRecall;
  final Future<void> Function(Attachment attachment)? onDownloadAttachment;

  const MessageBubble({
    super.key,
    required this.message,
    this.isDevMode = false,
    this.isLoading = false,
    this.isInlineEditing = false,
    this.inlineModelOptions = const [],
    this.initialInlineModelKey,
    this.versionMeta,
    this.onSelectVersion,
    this.onEdit,
    this.onSubmitInlineEdit,
    this.onCancelInlineEdit,
    this.onRegenerate,
    this.onChangeModel,
    this.onBranch,
    this.onRecall,
    this.onDownloadAttachment,
  });

  static final RegExp _complexMdRegex = RegExp(
    r'(^|\n)\s*(#{1,6}|[-*+]|\d+\.|>)\s',
  );

  bool _hasComplexMarkdown(String text) {
    if (text.contains('```') || text.contains('**') || text.contains('](')) {
      return true;
    }
    if (_complexMdRegex.hasMatch(text)) {
      return true;
    }
    return text.contains('\n|') && text.contains('|');
  }

  Future<void> _copy(BuildContext context, String text) async {
    if (text.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (error, stackTrace) {
      debugPrint('MessageBubble: copy failed: $error\n$stackTrace');
      return;
    }

    if (!context.mounted) return;

    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.copied),
          duration: const Duration(seconds: 1),
        ),
      );
  }

  Future<void> _showSelectableDialog(BuildContext context, String text) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isVi ? 'Chọn văn bản' : 'Select Text'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(child: SelectableText(text)),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _copy(context, text);
            },
            child: Text(AppLocalizations.of(dialogContext).copy),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppLocalizations.of(dialogContext).close),
          ),
        ],
      ),
    );
  }

  Future<void> _showMobileContextMenu(
    BuildContext context, {
    required bool isUser,
    required String copyText,
  }) async {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            if (copyText.isNotEmpty)
              ListTile(
                key: const ValueKey('bubble-menu-copy'),
                leading: const AlphaIcon(AlphaIcons.copy),
                title: Text(l10n.copy),
                onTap: () => Navigator.pop(sheetContext, 'copy'),
              ),
            if (copyText.isNotEmpty)
              ListTile(
                key: const ValueKey('bubble-menu-select'),
                leading: const AlphaIcon(AlphaIcons.selectAll),
                title: Text(isVi ? 'Chọn văn bản' : 'Select Text'),
                onTap: () => Navigator.pop(sheetContext, 'select'),
              ),
            if (isUser && onEdit != null)
              ListTile(
                key: const ValueKey('bubble-menu-edit'),
                leading: const AlphaIcon(AlphaIcons.edit),
                title: Text(l10n.edit),
                onTap: () => Navigator.pop(sheetContext, 'edit'),
              ),
            if (isUser && onRecall != null)
              ListTile(
                key: const ValueKey('bubble-menu-recall'),
                leading: const AlphaIcon(AlphaIcons.replay),
                title: Text(isVi ? 'Gửi lại prompt' : 'Recall Prompt'),
                onTap: () => Navigator.pop(sheetContext, 'recall'),
              ),
            if (!isUser && onRegenerate != null)
              ListTile(
                key: const ValueKey('bubble-menu-regenerate'),
                leading: const AlphaIcon(AlphaIcons.refresh),
                title: Text(l10n.regenerate),
                onTap: () => Navigator.pop(sheetContext, 'regenerate'),
              ),
            if (onBranch != null)
              ListTile(
                key: const ValueKey('bubble-menu-branch'),
                leading: const AlphaSignatureIcon.branch(size: 20),
                title: Text(
                  isVi ? 'Tạo nhánh hội thoại' : 'Branch Conversation',
                ),
                onTap: () => Navigator.pop(sheetContext, 'branch'),
              ),
            const SizedBox(height: 8),
          ],
        ),
        ),
      ),
    );
    if (!context.mounted || selected == null) return;
    _dispatchMenuAction(context, selected, copyText);
  }

  Future<void> _showDesktopContextMenu(
    BuildContext context, {
    required Offset globalPosition,
    required bool isUser,
    required String copyText,
  }) async {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;

    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        if (copyText.isNotEmpty)
          PopupMenuItem(
            value: 'copy',
            child: ListTile(
              dense: true,
              leading: const AlphaIcon(AlphaIcons.copy, size: 18),
              title: Text(l10n.copy),
            ),
          ),
        if (isUser && onEdit != null)
          PopupMenuItem(
            value: 'edit',
            child: ListTile(
              dense: true,
              leading: const AlphaIcon(AlphaIcons.edit, size: 18),
              title: Text(l10n.edit),
            ),
          ),
        if (isUser && onRecall != null)
          PopupMenuItem(
            value: 'recall',
            child: ListTile(
              dense: true,
              leading: const AlphaIcon(AlphaIcons.replay, size: 18),
              title: Text(isVi ? 'Gửi lại prompt' : 'Recall Prompt'),
            ),
          ),
        if (!isUser && onRegenerate != null)
          PopupMenuItem(
            value: 'regenerate',
            child: ListTile(
              dense: true,
              leading: const AlphaIcon(AlphaIcons.refresh, size: 18),
              title: Text(l10n.regenerate),
            ),
          ),
        if (onBranch != null)
          PopupMenuItem(
            value: 'branch',
            child: ListTile(
              dense: true,
              leading: const AlphaSignatureIcon.branch(size: 18),
              title: Text(
                isVi ? 'Tạo nhánh hội thoại' : 'Branch Conversation',
              ),
            ),
          ),
      ],
    );
    if (!context.mounted || selected == null) return;
    _dispatchMenuAction(context, selected, copyText);
  }

  void _dispatchMenuAction(
    BuildContext context,
    String action,
    String copyText,
  ) {
    switch (action) {
      case 'copy':
        _copy(context, copyText);
      case 'select':
        _showSelectableDialog(context, copyText);
      case 'edit':
        onEdit?.call();
      case 'recall':
        onRecall?.call();
      case 'regenerate':
        onRegenerate?.call();
      case 'branch':
        onBranch?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final codeBlockTheme = theme.extension<CodeBlockTheme>();

    final markdownStyle = MarkdownStyleSheet.fromTheme(theme).copyWith(
      codeBlockDecoration: BoxDecoration(
        color:
            codeBlockTheme?.background ??
            (isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF6F8FA)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : const Color(0xFFD8DEE4),
        ),
      ),
      codeBlockPadding: const EdgeInsets.all(16),
      codeBlockStyle: TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: AppColors.monoFontFallback,
        fontSize: 13.5,
        height: 1.6,
        color:
            codeBlockTheme?.foreground ??
            (isDark ? const Color(0xFFD4D4D4) : const Color(0xFF24292F)),
      ),
      inlineCodeStyle: TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: AppColors.monoFontFallback,
        fontSize: 13,
        color: isDark ? const Color(0xFFFFA198) : const Color(0xFFCF222E),
        backgroundColor: isDark
            ? Colors.white.withValues(alpha: 0.10)
            : const Color(0xFFF0F1F3),
      ),
    );

    final errorPayload = isUser ? null : AiErrorPayload.tryParse(message.content);
    final parsed = isUser
        ? _ParsedContent(thinking: null, answer: message.content)
        : (errorPayload != null
              ? const _ParsedContent(thinking: null, answer: '')
              : _parseThinkingContent(message.content));
    final copyText = parsed.answer.isNotEmpty ? parsed.answer : message.content;

    return LayoutBuilder(
      builder: (context, constraints) {
        final parentWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isPhone = parentWidth < 600;
        final horizontalMargin = isPhone ? 10.0 : 16.0;
        final availableWidth = (parentWidth - horizontalMargin * 2).clamp(
          0.0,
          double.infinity,
        );
        final maxUserWidth =
            isPhone ? availableWidth * 0.88 : availableWidth * 0.78;

        // Inline Edit card replaces the prompt bubble right in place.
        if (isUser && isInlineEditing && onSubmitInlineEdit != null) {
          return AlphaExpand(
            child: AlphaReveal(
              duration: AlphaMotion.fast,
              beginOffset: const Offset(0, 0.04),
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  width: availableWidth * (isPhone ? 0.96 : 0.84),
                  margin: EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: horizontalMargin,
                  ),
                  child: _InlinePromptEditor(
                    initialText: message.content,
                    modelOptions: inlineModelOptions,
                    initialModelKey: initialInlineModelKey,
                    onCancel: onCancelInlineEdit,
                    onSubmit: onSubmitInlineEdit!,
                  ),
                ),
              ),
            ),
          );
        }

        Widget? contentWidget;
        if (parsed.answer.isNotEmpty) {
          final innerText = isUser && !_hasComplexMarkdown(parsed.answer)
              ? (isPhone
                    ? Text(
                        parsed.answer,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.45,
                          color: colors.onPrimaryContainer,
                        ),
                      )
                    : SelectableText(
                        parsed.answer,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.45,
                          color: colors.onPrimaryContainer,
                        ),
                      ))
              : SmoothMarkdown(
                  data: parsed.answer,
                  styleSheet: isUser
                      ? markdownStyle.copyWith(
                          paragraphStyle: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.45,
                            color: colors.onPrimaryContainer,
                          ),
                        )
                      : markdownStyle,
                  codeBuilder: (code, language) {
                    return _CodeBlock(
                      code: code,
                      language: language,
                      isDark: isDark,
                      codeTheme: codeBlockTheme,
                    );
                  },
                  useEnhancedComponents: true,
                  selectable: !isPhone,
                  enableCache: true,
                );

          final decorated = Container(
            padding: EdgeInsets.symmetric(
              vertical: isUser ? 10 : 6,
              horizontal: isUser ? (isPhone ? 13 : 15) : 4,
            ),
            decoration: isUser
                ? BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(6),
                    ),
                  )
                : null,
            child: innerText,
          );

          contentWidget = GestureDetector(
            behavior: HitTestBehavior.translucent,
            onLongPress: isPhone
                ? () => _showMobileContextMenu(
                    context,
                    isUser: isUser,
                    copyText: copyText,
                  )
                : null,
            onSecondaryTapUp: !isPhone
                ? (details) => _showDesktopContextMenu(
                    context,
                    globalPosition: details.globalPosition,
                    isUser: isUser,
                    copyText: copyText,
                  )
                : null,
            child: decorated,
          );
        }

        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: isUser ? null : availableWidth,
            margin: EdgeInsets.symmetric(
              vertical: 6,
              horizontal: horizontalMargin,
            ),
            constraints: BoxConstraints(
              maxWidth: isUser ? maxUserWidth : availableWidth,
            ),
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (!isUser &&
                    message.modelLabel != null &&
                    message.modelLabel!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, left: 2),
                    child: Material(
                      color: colors.surfaceContainerHighest.withValues(
                        alpha: 0.85,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const ValueKey('assistant-model-badge'),
                        onTap: onChangeModel,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AlphaSignatureIcon.autoAi(
                                size: 12,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  message.modelLabel!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (onChangeModel != null) ...[
                                const SizedBox(width: 3),
                                AlphaIcon(
                                  AlphaIcons.swap,
                                  size: 12,
                                  color: colors.onSurfaceVariant,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // ATTACHMENTS
                if (message.attachments.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: isUser
                          ? WrapAlignment.end
                          : WrapAlignment.start,
                      children: message.attachments
                          .map(
                            (attachment) => MessageAttachmentPreview(
                              attachment: attachment,
                              onDownload: onDownloadAttachment,
                              alignEnd: isUser,
                            ),
                          )
                          .toList(),
                    ),
                  ),

                // INLINE LOADING STATE (immediate first-frame spinner after Send)
                if (!isUser && isLoading && message.content.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          key: const ValueKey('assistant-loading-spinner'),
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          Localizations.localeOf(context).languageCode == 'vi'
                              ? 'Đang phản hồi...'
                              : 'Thinking...',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),

                // FRIENDLY API ERROR RESPONSE CARD
                if (!isUser && errorPayload != null)
                  _ErrorResponseCard(
                    payload: errorPayload,
                    isDevMode: isDevMode,
                    onRetry: onRegenerate,
                    onChangeModel: onChangeModel,
                  ),

                // REASONING BLOCK (for DeepSeek R1 / OpenRouter thinking models)
                if (parsed.thinking != null && parsed.thinking!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _ThinkingDisclosure(text: parsed.thinking!),
                  ),

                // MESSAGE CONTENT
                ?contentWidget,

                // VERSION SWITCHER (`< 1/2 >`) FOR IN-CONVERSATION AUTO-BRANCH
                if (isUser && versionMeta != null && versionMeta!.totalVersions > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _VersionSwitcherPill(
                      meta: versionMeta!,
                      onSelectVersion: onSelectVersion,
                    ),
                  ),

                // DESKTOP / PC ACTION BAR (hidden on compact mobile for clean layout)
                if (!isPhone && message.content.isNotEmpty && errorPayload == null)
                  Padding(
                    key: const ValueKey('desktop-bubble-actions'),
                    padding: const EdgeInsets.only(top: 2),
                    child: Align(
                      alignment: isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Wrap(
                        spacing: 2,
                        runSpacing: 2,
                        children: [
                          _ActionButton(
                            icon: const AlphaIcon(AlphaIcons.copy, size: 17),
                            tooltip: AppLocalizations.of(context).copy,
                            onPressed: () => _copy(context, copyText),
                          ),
                          if (isUser && onRecall != null)
                            _ActionButton(
                              icon: const AlphaIcon(AlphaIcons.replay, size: 17),
                              tooltip:
                                  Localizations.localeOf(context).languageCode ==
                                      'vi'
                                  ? 'Gửi lại prompt'
                                  : 'Recall Prompt',
                              onPressed: onRecall!,
                            ),
                          if (isUser && onEdit != null)
                            _ActionButton(
                              icon: const AlphaIcon(AlphaIcons.edit, size: 17),
                              tooltip: AppLocalizations.of(context).edit,
                              onPressed: onEdit!,
                            ),
                          if (!isUser && onRegenerate != null)
                            _ActionButton(
                              icon: const AlphaIcon(AlphaIcons.refresh, size: 17),
                              tooltip: AppLocalizations.of(context).regenerate,
                              onPressed: onRegenerate!,
                            ),
                          if (onBranch != null)
                            _ActionButton(
                              icon: const AlphaSignatureIcon.branch(size: 17),
                              tooltip:
                                  Localizations.localeOf(context).languageCode ==
                                      'vi'
                                  ? 'Tạo nhánh hội thoại'
                                  : 'Branch Conversation',
                              onPressed: onBranch!,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _VersionSwitcherPill extends StatelessWidget {
  final PromptVersionMeta meta;
  final ValueChanged<int>? onSelectVersion;

  const _VersionSwitcherPill({
    required this.meta,
    this.onSelectVersion,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final pos = meta.availableIndices.indexOf(meta.activeVersionIndex);
    final canPrev = pos > 0;
    final canNext = pos >= 0 && pos < meta.availableIndices.length - 1;
    final displayPos = pos >= 0 ? pos + 1 : 1;

    return Container(
      key: const ValueKey('prompt-version-switcher'),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const ValueKey('prompt-version-prev'),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            padding: EdgeInsets.zero,
            icon: const AlphaIcon(AlphaIcons.chevronLeft, size: 16),
            onPressed: canPrev && onSelectVersion != null
                ? () => onSelectVersion!(meta.availableIndices[pos - 1])
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '$displayPos/${meta.totalVersions}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('prompt-version-next'),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            padding: EdgeInsets.zero,
            icon: const AlphaIcon(AlphaIcons.chevronRight, size: 16),
            onPressed: canNext && onSelectVersion != null
                ? () => onSelectVersion!(meta.availableIndices[pos + 1])
                : null,
          ),
        ],
      ),
    );
  }
}

class _InlinePromptEditor extends StatefulWidget {
  final String initialText;
  final List<InlineModelOption> modelOptions;
  final String? initialModelKey;
  final VoidCallback? onCancel;
  final void Function(String newText, InlineModelOption? selectedModel) onSubmit;

  const _InlinePromptEditor({
    required this.initialText,
    required this.modelOptions,
    required this.initialModelKey,
    required this.onCancel,
    required this.onSubmit,
  });

  @override
  State<_InlinePromptEditor> createState() => _InlinePromptEditorState();
}

class _InlinePromptEditorState extends State<_InlinePromptEditor> {
  late final TextEditingController _controller;
  String? _selectedModelKey;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    _selectedModelKey = widget.initialModelKey;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final l10n = AppLocalizations.of(context);

    final validSelectedKey = widget.modelOptions.any(
      (o) => o.key == _selectedModelKey,
    )
        ? _selectedModelKey
        : null;

    return Container(
      key: const ValueKey('inline-prompt-editor'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('inline-prompt-textfield'),
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: isVi ? 'Chỉnh sửa prompt...' : 'Edit prompt...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.all(10),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (widget.modelOptions.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      key: const ValueKey('inline-edit-model-dropdown'),
                      isExpanded: true,
                      isDense: true,
                      value: validSelectedKey,
                      hint: Text(
                        isVi ? 'Giữ model hiện tại' : 'Keep current model',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(
                            isVi ? 'Giữ model hiện tại' : 'Keep current model',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        for (final opt in widget.modelOptions)
                          DropdownMenuItem<String?>(
                            value: opt.key,
                            child: Text(
                              opt.label,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (next) =>
                          setState(() => _selectedModelKey = next),
                    ),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    key: const ValueKey('inline-edit-cancel'),
                    onPressed: widget.onCancel,
                    child: Text(l10n.cancel),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    key: const ValueKey('inline-edit-submit'),
                    onPressed: () {
                      final trimmed = _controller.text.trim();
                      if (trimmed.isEmpty) return;
                      InlineModelOption? chosen;
                      if (validSelectedKey != null) {
                        chosen = widget.modelOptions.firstWhere(
                          (o) => o.key == validSelectedKey,
                        );
                      }
                      widget.onSubmit(trimmed, chosen);
                    },
                    child: Text(isVi ? 'Lưu & gửi' : 'Save & Send'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ParsedContent {
  final String? thinking;
  final String answer;

  const _ParsedContent({required this.thinking, required this.answer});
}

final RegExp _thinkOpenTagRegex = RegExp(r'<think>', caseSensitive: false);
final RegExp _thinkCloseTagRegex = RegExp(r'</think>', caseSensitive: false);

_ParsedContent _parseThinkingContent(String raw) {
  final thoughts = <String>[];
  final answerParts = <String>[];
  var cursor = 0;
  var sawThinkTag = false;
  while (cursor < raw.length) {
    final openMatch = _thinkOpenTagRegex.firstMatch(raw.substring(cursor));
    if (openMatch == null) {
      final tail = raw.substring(cursor).trim();
      if (tail.isNotEmpty) answerParts.add(tail);
      break;
    }
    sawThinkTag = true;
    final absOpenStart = cursor + openMatch.start;
    final absOpenEnd = cursor + openMatch.end;
    final before = raw.substring(cursor, absOpenStart).trim();
    if (before.isNotEmpty) answerParts.add(before);

    final closeMatch = _thinkCloseTagRegex.firstMatch(raw.substring(absOpenEnd));
    if (closeMatch == null) {
      final unclosed = raw.substring(absOpenEnd).trim();
      if (unclosed.isNotEmpty) thoughts.add(unclosed);
      break;
    }
    final absCloseStart = absOpenEnd + closeMatch.start;
    final absCloseEnd = absOpenEnd + closeMatch.end;
    final block = raw.substring(absOpenEnd, absCloseStart).trim();
    if (block.isNotEmpty) thoughts.add(block);
    cursor = absCloseEnd;
  }
  return _ParsedContent(
    thinking: thoughts.isEmpty ? null : thoughts.join('\n\n'),
    answer: answerParts.isEmpty && thoughts.isEmpty && !sawThinkTag
        ? raw
        : answerParts.join('\n\n'),
  );
}

class _ErrorResponseCard extends StatelessWidget {
  final AiErrorPayload payload;
  final bool isDevMode;
  final VoidCallback? onRetry;
  final VoidCallback? onChangeModel;

  const _ErrorResponseCard({
    required this.payload,
    required this.isDevMode,
    this.onRetry,
    this.onChangeModel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final l10n = AppLocalizations.of(context);

    return Container(
      key: const ValueKey('error-response-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.errorContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.error.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AlphaIcon(
                AlphaIcons.error,
                size: 20,
                color: colors.error,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payload.title(isVi: isVi),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      payload.hint(isVi: isVi),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onRetry != null || onChangeModel != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onRetry != null)
                  FilledButton.tonalIcon(
                    onPressed: onRetry,
                    icon: const AlphaIcon(AlphaIcons.refresh, size: 16),
                    label: Text(l10n.retry),
                  ),
                if (onChangeModel != null)
                  OutlinedButton.icon(
                    onPressed: onChangeModel,
                    icon: const AlphaIcon(AlphaIcons.swap, size: 16),
                    label: Text(isVi ? 'Đổi model' : 'Change Model'),
                  ),
              ],
            ),
          ],
          if (isDevMode && payload.technicalDetail.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: const ValueKey('error-technical-details'),
                dense: true,
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(top: 6),
                leading: AlphaIcon(
                  AlphaIcons.code,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                title: Text(
                  isVi ? 'Chi tiết kỹ thuật' : 'Technical Details',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      payload.technicalDetail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontFamilyFallback: AppColors.monoFontFallback,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ThinkingDisclosure extends StatelessWidget {
  final String text;

  const _ThinkingDisclosure({required this.text});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: ExpansionTile(
        dense: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        leading: AlphaIcon(
          AlphaIcons.reasoning,
          size: 18,
          color: colors.primary,
        ),
        title: Text(
          l10n.thinkingProcess,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SelectableText(
              text,
              style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// ACTION BUTTON
// ============================================================

class _ActionButton extends StatelessWidget {
  final Widget icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: icon,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      onPressed: onPressed,
    );
  }
}

// ============================================================
// CODE BLOCK
// ============================================================

class _CodeBlock extends StatelessWidget {
  final String code;
  final String? language;
  final bool isDark;
  final CodeBlockTheme? codeTheme;

  const _CodeBlock({
    required this.code,
    required this.language,
    required this.isDark,
    required this.codeTheme,
  });

  String get _rawLanguage => (language ?? '').trim().toLowerCase();

  bool get _isTerminal => _rawLanguage == 'terminal';

  String get _displayLanguage {
    if (_isTerminal) return 'TERMINAL';
    if (_rawLanguage.isEmpty) return 'CODE';
    return _rawLanguage.toUpperCase();
  }

  String get _highlightLanguage {
    const aliases = {
      'terminal': 'bash',
      'console': 'bash',
      'sh': 'bash',
      'zsh': 'bash',
      'shell': 'bash',
      'c++': 'cpp',
      'cplusplus': 'cpp',
      'cc': 'cpp',
      'cxx': 'cpp',
      'hpp': 'cpp',
      'c#': 'cs',
      'csharp': 'cs',
      'js': 'javascript',
      'jsx': 'javascript',
      'mjs': 'javascript',
      'cjs': 'javascript',
      'ts': 'typescript',
      'tsx': 'typescript',
      'py': 'python',
      'py3': 'python',
      'python3': 'python',
      'rb': 'ruby',
      'rs': 'rust',
      'golang': 'go',
      'kt': 'kotlin',
      'kts': 'kotlin',
      'html': 'xml',
      'htm': 'xml',
      'svg': 'xml',
      'yml': 'yaml',
      'dockerfile': 'docker',
      'tf': 'hcl',
      'terraform': 'hcl',
      'ps1': 'powershell',
      'psm1': 'powershell',
      'bat': 'dos',
      'cmd': 'dos',
      'txt': 'plaintext',
      'text': 'plaintext',
      'plain': 'plaintext',
      'log': 'plaintext',
    };

    if (_rawLanguage.isEmpty) return 'plaintext';
    return aliases[_rawLanguage] ?? _rawLanguage;
  }

  Color get _backgroundColor {
    if (codeTheme != null) {
      return codeTheme!.background;
    }
    if (isDark) {
      return _isTerminal ? const Color(0xFF17191D) : const Color(0xFF1E1E1E);
    }
    return _isTerminal ? const Color(0xFFF1F3F5) : const Color(0xFFF6F8FA);
  }

  Color get _borderColor {
    if (isDark) {
      return Colors.white.withValues(alpha: _isTerminal ? 0.18 : 0.14);
    }
    return const Color(0xFFD8DEE4);
  }

  Future<void> _copyCode(BuildContext context) async {
    try {
      await Clipboard.setData(ClipboardData(text: code));
    } catch (error, stackTrace) {
      debugPrint('MessageBubble: code copy failed: $error\n$stackTrace');
      return;
    }

    if (!context.mounted) return;

    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(_isTerminal ? l10n.copiedCommand : l10n.copiedCode),
          duration: const Duration(seconds: 1),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final foreground =
        codeTheme?.foreground ??
        (isDark ? const Color(0xFFD4D4D4) : const Color(0xFF24292F));

    final highlightTheme = Map<String, TextStyle>.from(
      isDark ? atomOneDarkTheme : atomOneLightTheme,
    );

    highlightTheme['root'] = (highlightTheme['root'] ?? const TextStyle())
        .copyWith(backgroundColor: Colors.transparent, color: foreground);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _displayLanguage,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: isDark
                        ? const Color(0xFFC9B8FF)
                        : const Color(0xFF6941C6),
                  ),
                ),
              ),
              IconButton(
                tooltip: AppLocalizations.of(context).copy,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: AlphaIcon(AlphaIcons.copy, size: 16, color: foreground),
                onPressed: () => _copyCode(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectionArea(
              child: HighlightView(
                code,
                language: _highlightLanguage,
                theme: highlightTheme,
                padding: EdgeInsets.zero,
                textStyle: const TextStyle(
                  fontFamily: 'monospace',
                  fontFamilyFallback: AppColors.monoFontFallback,
                  fontSize: 13.5,
                  height: 1.6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
