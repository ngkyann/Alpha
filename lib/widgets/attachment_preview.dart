import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/attachment.dart';
import '../platform/file_bridge.dart';
import '../services/attachment/models/attachment_input.dart';

/// Shared formatting and icon helpers for attachments across composer and chat.
class AttachmentUiUtils {
  AttachmentUiUtils._();

  static String formatSize(
    int? bytes, {
    String unknownLabel = '',
  }) {
    if (bytes == null || bytes < 0) return unknownLabel;
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static IconData iconForName(String name, {bool filled = false}) {
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    return switch (ext) {
      'pdf' =>
        filled ? Icons.picture_as_pdf_rounded : Icons.picture_as_pdf_outlined,
      'doc' || 'docx' || 'txt' || 'md' =>
        filled ? Icons.description_rounded : Icons.description_outlined,
      'xls' || 'xlsx' || 'csv' =>
        filled ? Icons.table_chart_rounded : Icons.table_chart_outlined,
      'ppt' || 'pptx' =>
        filled ? Icons.slideshow_rounded : Icons.slideshow_outlined,
      'png' ||
      'jpg' ||
      'jpeg' ||
      'webp' ||
      'gif' ||
      'bmp' ||
      'tif' ||
      'tiff' ||
      'heic' ||
      'heif' => filled ? Icons.image_rounded : Icons.image_outlined,
      _ =>
        filled
            ? Icons.insert_drive_file_rounded
            : Icons.insert_drive_file_outlined,
    };
  }
}

/// Compact attachment chip displayed inside the message composer bar.
class ComposerAttachmentPreview extends StatelessWidget {
  final AttachmentInput file;
  final VoidCallback? onRemove;

  const ComposerAttachmentPreview({
    super.key,
    required this.file,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: 220,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          if (file.isImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: FileBridge.buildImage(
                path: file.path,
                bytes: file.bytes,
                width: 42,
                height: 42,
                fit: BoxFit.cover,
                cacheWidth: 84,
                errorBuilder: (_, _, _) => Icon(
                  Icons.image_outlined,
                  color: colors.primary,
                  size: 25,
                ),
              ),
            )
          else
            Icon(
              AttachmentUiUtils.iconForName(file.name, filled: true),
              color: colors.primary,
              size: 25,
            ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  AttachmentUiUtils.formatSize(
                    file.size,
                    unknownLabel: l10n.unknownSize,
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.removeAttachment,
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 17),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

/// Attachment preview rendered inside a chat message bubble.
class MessageAttachmentPreview extends StatelessWidget {
  final Attachment attachment;
  final Future<void> Function(Attachment attachment)? onDownload;
  final bool alignEnd;

  const MessageAttachmentPreview({
    super.key,
    required this.attachment,
    this.onDownload,
    this.alignEnd = false,
  });

  @override
  Widget build(BuildContext context) {
    if (attachment.isImage) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: alignEnd
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openImage(context),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 240,
                    maxHeight: 200,
                  ),
                  child: FileBridge.buildImage(
                    path: attachment.path,
                    inlineBase64: attachment.inlineData,
                    cacheWidth: 480,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return _fileCard(context);
                    },
                  ),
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
    try {
      final exists = await FileBridge.exists(
        attachment.path,
        inlineBase64: attachment.inlineData,
      );
      if (!exists || !context.mounted) return;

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
                      child: FileBridge.buildImage(
                        path: attachment.path,
                        inlineBase64: attachment.inlineData,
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
      debugPrint(
        'MessageAttachmentPreview: unable to open image: $error\n$stackTrace',
      );
    }
  }

  Widget _fileCard(BuildContext context) {
    final theme = Theme.of(context);
    final size = AttachmentUiUtils.formatSize(attachment.size);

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
            attachment.isImage
                ? Icons.image_outlined
                : AttachmentUiUtils.iconForName(attachment.name),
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
                if (size.isNotEmpty) Text(size, style: theme.textTheme.bodySmall),
                if (onDownload != null) _downloadButton(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _downloadButton(BuildContext context) {
    return TextButton.icon(
      onPressed: onDownload == null ? null : () => onDownload!(attachment),
      icon: const Icon(Icons.download_outlined, size: 16),
      label: Text(AppLocalizations.of(context).download),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
