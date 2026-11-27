import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smooth_markdown/flutter_smooth_markdown.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_highlight/themes/atom-one-light.dart';

import '../models/chat_message.dart';
import '../models/attachment.dart';
import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onEdit;
  final Future<void> Function(Attachment attachment)? onDownloadAttachment;

  const MessageBubble({
    super.key,
    required this.message,
    this.onEdit,
    this.onDownloadAttachment,
  });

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
        fontFamily: 'Consolas',
        fontSize: 14,
        height: 1.65,
        color:
            codeBlockTheme?.foreground ??
            (isDark ? const Color(0xFFD4D4D4) : const Color(0xFF24292F)),
      ),
      inlineCodeStyle: TextStyle(
        fontFamily: 'Consolas',
        fontSize: 13,
        color: isDark ? const Color(0xFFFFA198) : const Color(0xFFCF222E),
        backgroundColor: isDark
            ? Colors.white.withValues(alpha: 0.10)
            : const Color(0xFFF0F1F3),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final parentWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isPhone = parentWidth < 600;
        final horizontalMargin = isPhone ? 8.0 : 12.0;
        final availableWidth = (parentWidth - horizontalMargin * 2).clamp(
          0.0,
          double.infinity,
        );
        // Tính theo vùng chat thực tế, không theo toàn bộ chiều rộng màn hình.
        final maxBubbleWidth = isPhone ? availableWidth : parentWidth * 0.92;

        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: isUser ? null : maxBubbleWidth,
            margin: EdgeInsets.symmetric(
              vertical: 6,
              horizontal: horizontalMargin,
            ),
            constraints: BoxConstraints(
              maxWidth: isUser ? maxBubbleWidth * 0.96 : maxBubbleWidth,
            ),
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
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
                            (attachment) => _AttachmentPreview(
                              attachment: attachment,
                              onDownload: onDownloadAttachment,
                            ),
                          )
                          .toList(),
                    ),
                  ),

                // MESSAGE CONTENT
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: isPhone ? 12 : 14,
                  ),
                  decoration: BoxDecoration(
                    color: isUser
                        ? theme.colorScheme.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: 0.45,
                      ),
                      width: 0.8,
                    ),
                  ),
                  child: message.content.isEmpty
                      ? const SizedBox.shrink()
                      : SmoothMarkdown(
                          data: message.content,
                          styleSheet: markdownStyle,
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
                    padding: const EdgeInsets.only(top: 3, right: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ActionButton(
                            icon: Icons.copy_rounded,
                            tooltip: AppLocalizations.of(context).copy,
                            onPressed: () => _copy(context, message.content),
                          ),
                          if (isUser && onEdit != null)
                            _ActionButton(
                              icon: Icons.edit_outlined,
                              tooltip: AppLocalizations.of(context).edit,
                              onPressed: onEdit!,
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

// ============================================================
// ATTACHMENT PREVIEW
// ============================================================

class _AttachmentPreview extends StatelessWidget {
  final Attachment attachment;
  final Future<void> Function(Attachment attachment)? onDownload;

  const _AttachmentPreview({required this.attachment, this.onDownload});

  String _formatSize(int? size) {
    if (size == null) return '';

    if (size < 1024) return '$size B';

    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1)} KB';
    }

    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  IconData _getIcon() {
    final extension = attachment.name.split('.').last.toLowerCase();

    return switch (extension) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'docx' => Icons.description_outlined,
      'xlsx' || 'csv' => Icons.table_chart_outlined,
      'pptx' => Icons.slideshow_outlined,
      'txt' || 'md' => Icons.text_snippet_outlined,
      'png' ||
      'jpg' ||
      'jpeg' ||
      'webp' ||
      'gif' ||
      'bmp' ||
      'tif' ||
      'tiff' ||
      'heic' ||
      'heif' => Icons.image_outlined,
      _ => Icons.insert_drive_file_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (attachment.isImage) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openImage(context),
                child: Image.file(
                  File(attachment.path),
                  width: 180,
                  height: 140,
                  cacheWidth: 360,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return _fileCard(context);
                  },
                ),
              ),
            ),
          ),
          if (onDownload != null) ...[
            const SizedBox(height: 2),
            _downloadButton(context),
          ],
        ],
      );
    }

    return _fileCard(context);
  }

  Future<void> _openImage(BuildContext context) async {
    final imageFile = File(attachment.path);

    try {
      if (!await imageFile.exists() || !context.mounted) return;

      await showDialog<void>(
        context: context,
        barrierColor: Colors.black87,
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(12),
          child: SizedBox(
            width: MediaQuery.sizeOf(dialogContext).width * 0.92,
            height: MediaQuery.sizeOf(dialogContext).height * 0.84,
            child: Stack(
              children: [
                SizedBox.expand(
                  child: InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 5,
                    child: Center(
                      child: Image.file(
                        imageFile,
                        fit: BoxFit.contain,
                        cacheWidth: 1800,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white70,
                              size: 56,
                            ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton.filledTonal(
                    tooltip: AppLocalizations.of(dialogContext).close,
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('MessageBubble: unable to open image: $error\n$stackTrace');
    }
  }

  Widget _fileCard(BuildContext context) {
    final theme = Theme.of(context);
    final size = _formatSize(attachment.size);

    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            attachment.isImage ? Icons.image_outlined : _getIcon(),
            size: 30,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  attachment.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                if (size.isNotEmpty)
                  Text(size, style: theme.textTheme.bodySmall),
                if (onDownload != null) _downloadButton(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _downloadButton(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: onDownload == null ? null : () => onDownload!(attachment),
        icon: const Icon(Icons.download_outlined, size: 16),
        label: Text(AppLocalizations.of(context).download),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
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

  // Chỉ nhận diện terminal khi AI khai báo rõ ràng.
  bool get _isTerminal => _rawLanguage == 'terminal';

  // Tên hiển thị trên header.
  String get _displayLanguage {
    if (_isTerminal) return 'TERMINAL';

    if (_rawLanguage.isEmpty) return 'CODE';

    return _rawLanguage.toUpperCase();
  }

  // Chuyển alias về tên ngôn ngữ highlighter.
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
          // HEADER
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

          // CODE CONTENT
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectionArea(
              child: HighlightView(
                code,
                language: _highlightLanguage,
                theme: highlightTheme,
                padding: EdgeInsets.zero,
                textStyle: const TextStyle(
                  fontFamily: 'Consolas',
                  fontSize: 14,
                  height: 1.65,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
