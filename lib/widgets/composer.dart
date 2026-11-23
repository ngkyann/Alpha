import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

class ComposerSubmission {
  final String text;
  final List<PlatformFile> files;

  const ComposerSubmission({required this.text, required this.files});
}

class Composer extends StatefulWidget {
  final ValueChanged<ComposerSubmission> onSend;
  final bool enabled;
  final String? initialText;
  final VoidCallback? onClearInitialText;

  const Composer({
    super.key,
    required this.onSend,
    this.enabled = true,
    this.initialText,
    this.onClearInitialText,
  });

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _controller = TextEditingController();
  final List<PlatformFile> _selectedFiles = [];

  @override
  void didUpdateWidget(covariant Composer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.initialText != null &&
        widget.initialText != oldWidget.initialText) {
      _controller.text = widget.initialText!;
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: _controller.text.length),
      );
      widget.onClearInitialText?.call();
    }
  }

  Future<void> _pickFiles() async {
    if (!widget.enabled) return;

    final files = await FilePicker.pickFiles();

    if (!mounted || files.isEmpty) return;

    setState(() {
      for (final file in files) {
        final alreadySelected = _selectedFiles.any(
          (item) => item.path == file.path && item.name == file.name,
        );

        if (!alreadySelected) {
          _selectedFiles.add(file);
        }
      }
    });
  }

  void _removeFile(int index) {
    setState(() {
      _selectedFiles.removeAt(index);
    });
  }

  void _submit() {
    final text = _controller.text.trim();

    if (!widget.enabled || (text.isEmpty && _selectedFiles.isEmpty)) {
      return;
    }

    widget.onSend(
      ComposerSubmission(text: text, files: List.unmodifiable(_selectedFiles)),
    );

    _controller.clear();

    setState(() {
      _selectedFiles.clear();
    });
  }

  String _formatSize(int? bytes) {
    if (bytes == null) return 'Không rõ dung lượng';
    if (bytes < 1024) return '$bytes B';

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_selectedFiles.isNotEmpty)
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedFiles.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final file = _selectedFiles[index];

                    return Container(
                      width: 190,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.insert_drive_file_outlined,
                            color: colors.primary,
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  file.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  _formatSize(file.lengthSync()),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: widget.enabled
                                ? () => _removeFile(index)
                                : null,
                            icon: const Icon(Icons.close, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  onPressed: widget.enabled ? _pickFiles : null,
                  icon: const Icon(Icons.attach_file),
                  tooltip: 'Đính kèm tệp',
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 5,
                    enabled: widget.enabled,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      hintText: 'Nhập tin nhắn...',
                      filled: true,
                      fillColor: colors.surface,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed:
                      widget.enabled &&
                          (_controller.text.trim().isNotEmpty ||
                              _selectedFiles.isNotEmpty)
                      ? _submit
                      : null,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
