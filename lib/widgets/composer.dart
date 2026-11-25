import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ComposerSubmission {
  final String text;
  final List<PlatformFile> files;

  const ComposerSubmission({required this.text, required this.files});
}

class Composer extends StatefulWidget {
  final ValueChanged<ComposerSubmission> onSend;
  final VoidCallback? onStop;
  final bool isGenerating;
  final bool enabled;
  final String? initialText;
  final VoidCallback? onClearInitialText;

  const Composer({
    super.key,
    required this.onSend,
    this.onStop,
    this.isGenerating = false,
    this.enabled = true,
    this.initialText,
    this.onClearInitialText,
  });

  @override
  State<Composer> createState() => ComposerState();
}

class ComposerState extends State<Composer> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final List<PlatformFile> _selectedFiles = [];

  bool get _canSubmit =>
      widget.enabled &&
      !widget.isGenerating &&
      (_controller.text.trim().isNotEmpty || _selectedFiles.isNotEmpty);

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!isEnter) return KeyEventResult.ignored;

    final isDesktop =
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;
    if (!isDesktop) return KeyEventResult.ignored;

    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed && widget.isGenerating) {
      widget.onStop?.call();
      return KeyEventResult.handled;
    }

    if (keys.isShiftPressed) return KeyEventResult.ignored;

    if (!keys.isControlPressed && !widget.isGenerating) {
      _submit();
      return KeyEventResult.handled;
    }

    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant Composer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialText != null &&
        widget.initialText != oldWidget.initialText) {
      _controller.value = TextEditingValue(
        text: widget.initialText!,
        selection: TextSelection.collapsed(offset: widget.initialText!.length),
      );
      widget.onClearInitialText?.call();
      _focusNode.requestFocus();
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> pickFiles() async {
    if (!widget.enabled || widget.isGenerating) return;
    final result = await FilePicker.pickFiles();
    if (!mounted || result.isEmpty) return;

    setState(() {
      for (final file in result) {
        final duplicate = _selectedFiles.any(
          (item) => item.path == file.path && item.name == file.name,
        );
        if (!duplicate) _selectedFiles.add(file);
      }
    });
  }

  void _removeFile(int index) {
    setState(() => _selectedFiles.removeAt(index));
  }

  void _submit() {
    if (!_canSubmit) return;
    widget.onSend(
      ComposerSubmission(
        text: _controller.text.trim(),
        files: List.unmodifiable(_selectedFiles),
      ),
    );
    _controller.clear();
    setState(_selectedFiles.clear);
  }

  String _formatSize(int? bytes) {
    if (bytes == null) return 'Dung lượng không rõ';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  IconData _fileIcon(String name) {
    final ext = name.split('.').last.toLowerCase();
    return switch (ext) {
      'pdf' => Icons.picture_as_pdf_rounded,
      'doc' || 'docx' || 'txt' || 'md' => Icons.description_rounded,
      'xls' || 'xlsx' || 'csv' => Icons.table_chart_rounded,
      'ppt' || 'pptx' => Icons.slideshow_rounded,
      'png' || 'jpg' || 'jpeg' || 'webp' || 'gif' => Icons.image_rounded,
      _ => Icons.insert_drive_file_rounded,
    };
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_selectedFiles.isNotEmpty) ...[
                  SizedBox(
                    height: 76,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _selectedFiles.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final file = _selectedFiles[index];
                        return Container(
                          width: 220,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _fileIcon(file.name),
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
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    FutureBuilder<int?>(
                                      future: file.length(),
                                      builder: (context, snapshot) {
                                        return Text(
                                          _formatSize(snapshot.data),
                                          style: theme.textTheme.bodySmall,
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Bỏ tệp',
                                onPressed:
                                    widget.enabled && !widget.isGenerating
                                    ? () => _removeFile(index)
                                    : null,
                                icon: const Icon(Icons.close_rounded, size: 17),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Container(
                  padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: _focusNode.hasFocus
                          ? colors.primary.withValues(alpha: 0.75)
                          : colors.outlineVariant,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: theme.brightness == Brightness.dark
                              ? 0.12
                              : 0.045,
                        ),
                        blurRadius: 18,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Focus(
                    onKeyEvent: _handleKeyEvent,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: 'Đính kèm tệp',
                          onPressed: widget.enabled && !widget.isGenerating
                              ? pickFiles
                              : null,
                          icon: const Icon(Icons.add_rounded),
                          style: IconButton.styleFrom(
                            foregroundColor: colors.onSurfaceVariant,
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            focusNode: _focusNode,
                            minLines: 1,
                            maxLines: 6,
                            enabled: widget.enabled,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.newline,
                            decoration: const InputDecoration(
                              hintText: 'Nhắn tin cho Alpha...',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: IconButton.filled(
                            tooltip: widget.isGenerating
                                ? 'Dừng phản hồi'
                                : 'Gửi tin nhắn',
                            onPressed: widget.isGenerating
                                ? widget.onStop
                                : (_canSubmit ? _submit : null),
                            icon: Icon(
                              widget.isGenerating
                                  ? Icons.stop_rounded
                                  : Icons.arrow_upward_rounded,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: widget.isGenerating
                                  ? colors.error
                                  : colors.primary,
                              foregroundColor: widget.isGenerating
                                  ? colors.onError
                                  : colors.onPrimary,
                              disabledBackgroundColor:
                                  colors.surfaceContainerHighest,
                              disabledForegroundColor: colors.onSurfaceVariant,
                              fixedSize: const Size(42, 42),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Alpha có thể mắc lỗi. Hãy kiểm tra thông tin quan trọng.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
