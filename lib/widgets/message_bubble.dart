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
import 'attachment_preview.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onEdit;
  final VoidCallback? onRegenerate;
  final VoidCallback? onBranch;
  final VoidCallback? onRecall;
  final Future<void> Function(Attachment attachment)? onDownloadAttachment;

  const MessageBubble({
    super.key,
    required this.message,
    this.onEdit,
    this.onRegenerate,
    this.onBranch,
    this.onRecall,
    this.onDownloadAttachment,
  });

  bool _hasComplexMarkdown(String text) {
    if (text.contains('```') || text.contains('**') || text.contains('](')) {
      return true;
    }
    if (RegExp(r'(^|\n)\s*(#{1,6}|[-*+]|\d+\.|>)\s').hasMatch(text)) {
      return true;
    }
    return text.contains('\n|') && text.contains('|');
  }

  Future<void> _copy(BuildContext context, String text) async {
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

    final parsed = isUser
        ? _ParsedContent(thinking: null, answer: message.content)
        : _parseThinkingContent(message.content);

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
        final maxUserWidth = isPhone ? availableWidth * 0.88 : availableWidth * 0.78;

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
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest.withValues(
                          alpha: 0.8,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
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
                        ],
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
                            ),
                          )
                          .toList(),
                    ),
                  ),

                // REASONING BLOCK (for DeepSeek R1 / OpenRouter thinking models)
                if (parsed.thinking != null && parsed.thinking!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _ThinkingDisclosure(text: parsed.thinking!),
                  ),

                // MESSAGE CONTENT
                if (parsed.answer.isNotEmpty)
                  Container(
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
                    child: isUser && !_hasComplexMarkdown(parsed.answer)
                        ? SelectableText(
                            parsed.answer,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.45,
                              color: colors.onPrimaryContainer,
                            ),
                          )
                        : SmoothMarkdown(
                            data: parsed.answer,
                            styleSheet: isUser
                                ? markdownStyle.copyWith(
                                    paragraphStyle: theme.textTheme.bodyMedium
                                        ?.copyWith(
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
                            selectable: true,
                            enableCache: true,
                          ),
                  ),

                // MESSAGE ACTIONS
                if (message.content.isNotEmpty)
                  Padding(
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
                            icon: Icons.copy_rounded,
                            tooltip: AppLocalizations.of(context).copy,
                            onPressed: () => _copy(
                              context,
                              parsed.answer.isNotEmpty
                                  ? parsed.answer
                                  : message.content,
                            ),
                          ),
                          if (isUser && onRecall != null)
                            _ActionButton(
                              icon: Icons.replay_rounded,
                              tooltip:
                                  Localizations.localeOf(context).languageCode ==
                                      'vi'
                                  ? 'Gửi lại prompt'
                                  : 'Recall Prompt',
                              onPressed: onRecall!,
                            ),
                          if (isUser && onEdit != null)
                            _ActionButton(
                              icon: Icons.edit_outlined,
                              tooltip: AppLocalizations.of(context).edit,
                              onPressed: onEdit!,
                            ),
                          if (!isUser && onRegenerate != null)
                            _ActionButton(
                              icon: Icons.refresh_rounded,
                              tooltip: AppLocalizations.of(context).regenerate,
                              onPressed: onRegenerate!,
                            ),
                          if (onBranch != null)
                            _ActionButton(
                              icon: Icons.call_split_rounded,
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

class _ParsedContent {
  final String? thinking;
  final String answer;

  const _ParsedContent({required this.thinking, required this.answer});
}

_ParsedContent _parseThinkingContent(String raw) {
  final openIdx = raw.indexOf('<think>');
  if (openIdx < 0) {
    return _ParsedContent(thinking: null, answer: raw);
  }
  final closeIdx = raw.indexOf('</think>', openIdx + 7);
  if (closeIdx < 0) {
    final thinking = raw.substring(openIdx + 7).trim();
    final prefix = raw.substring(0, openIdx).trim();
    return _ParsedContent(thinking: thinking, answer: prefix);
  }
  final thinking = raw.substring(openIdx + 7, closeIdx).trim();
  final before = raw.substring(0, openIdx).trim();
  final after = raw.substring(closeIdx + 8).trim();
  final answer = [before, after].where((s) => s.isNotEmpty).join('\n\n');
  return _ParsedContent(thinking: thinking, answer: answer);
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
        leading: Icon(
          Icons.psychology_outlined,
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
  final IconData icon;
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
      icon: Icon(icon, size: 17),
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
    if (codeTheme != null && isDark) {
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
                icon: Icon(Icons.copy_rounded, size: 16, color: foreground),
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
