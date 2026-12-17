import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/responsive.dart';
import '../l10n/app_localizations.dart';
import '../services/attachment/models/attachment_input.dart';
import '../services/custom_shortcuts_service.dart';
import 'attachment_preview.dart';

class ComposerSubmission {
  final String text;
  final List<AttachmentInput> files;

  const ComposerSubmission({required this.text, required this.files});
}

class Composer extends StatefulWidget {
  final ValueChanged<ComposerSubmission> onSend;
  final VoidCallback? onStop;
  final bool isGenerating;
  final bool enabled;
  final String? initialText;
  final VoidCallback? onClearInitialText;
  final String? activeRouteLabel;
  final VoidCallback? onTapRoutePill;
  final List<String> availableAtlTags;
  final List<PromptShortcut> promptShortcuts;
  final bool preferPaidSlot;
  final ValueChanged<bool>? onTogglePreferPaid;

  const Composer({
    super.key,
    required this.onSend,
    this.onStop,
    this.isGenerating = false,
    this.enabled = true,
    this.initialText,
    this.onClearInitialText,
    this.activeRouteLabel,
    this.onTapRoutePill,
    this.availableAtlTags = const [],
    this.promptShortcuts = const [],
    this.preferPaidSlot = false,
    this.onTogglePreferPaid,
  });

  @override
  State<Composer> createState() => ComposerState();
}

class ComposerState extends State<Composer> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _imagePicker = ImagePicker();
  final List<AttachmentInput> _selectedFiles = [];

  bool _isPicking = false;

  bool get _canSubmit =>
      widget.enabled &&
      !widget.isGenerating &&
      (_controller.text.trim().isNotEmpty || _selectedFiles.isNotEmpty);

  bool get _supportsGallery =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!isEnter) return KeyEventResult.ignored;

    if (!AppBreakpoints.supportsDesktopShortcuts(context)) {
      return KeyEventResult.ignored;
    }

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
    _focusNode.addListener(_onFocusChanged);

    final initialText = widget.initialText;
    if (initialText != null) {
      _applyInitialText(initialText);
    }
  }

  @override
  void didUpdateWidget(covariant Composer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialText != null &&
        widget.initialText != oldWidget.initialText) {
      _applyInitialText(widget.initialText!);
    }
  }

  void _applyInitialText(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onClearInitialText?.call();
      _focusNode.requestFocus();
    });
  }

  void setText(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _focusNode.requestFocus();
  }

  void _insertAtlTag(String tag) {
    final current = _controller.text;
    final prefix = current.isEmpty || current.endsWith(' ') ? '' : ' ';
    final next = '$current$prefix$tag ';
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _focusNode.requestFocus();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  String _localized(String vi, String en) {
    return Localizations.localeOf(context).languageCode == 'vi' ? vi : en;
  }

  Future<void> _chooseAttachmentSource() async {
    if (!widget.enabled || widget.isGenerating || _isPicking) return;

    if (!_supportsGallery) {
      await pickFiles();
      return;
    }

    setState(() => _isPicking = true);
    String? source;
    try {
      final l10n = AppLocalizations.of(context);
      source = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(
                  _localized('Chọn ảnh từ thư viện', 'Choose photos'),
                ),
                onTap: () => Navigator.pop(sheetContext, 'gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.attach_file_rounded),
                title: Text(l10n.addAttachment),
                onTap: () => Navigator.pop(sheetContext, 'files'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }

    if (!mounted) return;
    if (source == 'gallery') {
      await _pickGalleryImages();
    } else if (source == 'files') {
      await pickFiles();
    }
  }

  /// Public method used by the Ctrl+F shortcut to open the file picker.
  Future<void> pickFiles() async {
    if (!widget.enabled || widget.isGenerating || _isPicking) return;
    setState(() => _isPicking = true);

    try {
      final result = await FilePicker.pickFiles();
      if (!mounted || result.isEmpty) return;

      final picked = <AttachmentInput>[];
      for (final file in result) {
        final path = file.path;
        if (kIsWeb || path == null || path.isEmpty) {
          final bytes = await file.readAsBytes();
          if (bytes.isEmpty) continue;
          picked.add(
            AttachmentInput(
              name: file.name,
              path: '',
              size: bytes.length,
              bytes: bytes,
            ),
          );
          continue;
        }
        picked.add(
          AttachmentInput(
            name: file.name,
            path: path,
            size: await file.length(),
          ),
        );
      }
      _addPickedFiles(picked);
    } catch (error, stackTrace) {
      debugPrint('[Composer] File picker error: $error');
      debugPrintStack(stackTrace: stackTrace);
      _showPickerError();
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _pickGalleryImages() async {
    if (!widget.enabled || widget.isGenerating || _isPicking) return;
    setState(() => _isPicking = true);

    try {
      final images = await _imagePicker.pickMultiImage();
      if (!mounted || images.isEmpty) return;

      final picked = <AttachmentInput>[];
      for (final image in images) {
        if (kIsWeb || image.path.isEmpty) {
          final bytes = await image.readAsBytes();
          if (bytes.isEmpty) continue;
          picked.add(
            AttachmentInput(
              name: image.name,
              path: '',
              size: bytes.length,
              bytes: bytes,
            ),
          );
        } else {
          final size = await image.length();
          picked.add(
            AttachmentInput(name: image.name, path: image.path, size: size),
          );
        }
      }
      _addPickedFiles(picked);
    } catch (error, stackTrace) {
      debugPrint('[Composer] Image picker error: $error');
      debugPrintStack(stackTrace: stackTrace);
      _showPickerError();
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _showPickerError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            _localized(
              'Không thể mở trình chọn tệp.',
              'Could not open picker.',
            ),
          ),
        ),
      );
  }

  void _addPickedFiles(List<AttachmentInput> files) {
    if (!mounted || files.isEmpty) return;
    setState(() {
      for (final file in files) {
        final duplicate = _selectedFiles.any(
          (item) =>
              (file.path.isNotEmpty && item.path == file.path) ||
              (item.name == file.name && item.size == file.size),
        );
        if (!duplicate) _selectedFiles.add(file);
      }
    });
  }

  void _removeFile(int index) {
    setState(() => _selectedFiles.removeAt(index));
  }

  void _applyShortcut(PromptShortcut shortcut) {
    final current = _controller.text.trim();
    if (shortcut.template.contains('{{input}}') && current.isEmpty) {
      // Pre-fill command prefix so user can type topic before sending.
      final text = '${shortcut.trigger} ';
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _focusNode.requestFocus();
      return;
    }
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final expanded = CustomShortcutsService.applyLocalized(
      shortcut,
      current,
      isVi: isVi,
    );
    _controller.value = TextEditingValue(
      text: expanded,
      selection: TextSelection.collapsed(offset: expanded.length),
    );
    _focusNode.requestFocus();
  }

  void _submit() {
    if (!_canSubmit) return;

    var rawText = _controller.text.trim();
    final matched = CustomShortcutsService().matchTypedInput(
      rawText,
      widget.promptShortcuts,
    );
    if (matched != null) {
      final isVi = Localizations.localeOf(context).languageCode == 'vi';
      final firstSpace = rawText.indexOf(RegExp(r'\s'));
      final argText = firstSpace < 0
          ? ''
          : rawText.substring(firstSpace + 1).trim();
      rawText = CustomShortcutsService.applyLocalized(
        matched,
        argText,
        isVi: isVi,
      );
    }

    final submission = ComposerSubmission(
      text: rawText,
      files: List<AttachmentInput>.unmodifiable(_selectedFiles),
    );

    _controller.clear();
    setState(_selectedFiles.clear);
    widget.onSend(submission);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _focusNode.removeListener(_onFocusChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final showDesktopHint = AppBreakpoints.supportsDesktopShortcuts(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.readingMaxWidth,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.promptShortcuts.any((s) => s.enabled && s.pinnedToBar) ||
                    widget.onTogglePreferPaid != null) ...[
                  Builder(
                    builder: (context) {
                      final isVi =
                          Localizations.localeOf(context).languageCode == 'vi';
                      return SizedBox(
                        height: 32,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            if (widget.onTogglePreferPaid != null)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide.none,
                                  backgroundColor:
                                      colors.surfaceContainerHighest.withValues(
                                        alpha: 0.55,
                                      ),
                                  avatar: Icon(
                                    widget.preferPaidSlot
                                        ? Icons.verified_user_rounded
                                        : Icons.shield_outlined,
                                    size: 14,
                                  ),
                                  label: Text(
                                    isVi
                                        ? (widget.preferPaidSlot
                                              ? 'Key trả phí'
                                              : 'Tự động key')
                                        : (widget.preferPaidSlot
                                              ? 'Paid Key'
                                              : 'Auto Key'),
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  selected: widget.preferPaidSlot,
                                  onSelected: widget.enabled
                                      ? widget.onTogglePreferPaid
                                      : null,
                                ),
                              ),
                            for (final shortcut in widget.promptShortcuts.where(
                              (s) => s.enabled && s.pinnedToBar,
                            ))
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide.none,
                                  backgroundColor:
                                      colors.surfaceContainerHighest.withValues(
                                        alpha: 0.45,
                                      ),
                                  label: Text(
                                    '${shortcut.trigger} · ${CustomShortcutsService.displayTitle(shortcut, isVi: isVi)}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  onPressed:
                                      widget.enabled && !widget.isGenerating
                                      ? () => _applyShortcut(shortcut)
                                      : null,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                ],
                if (_selectedFiles.isNotEmpty) ...[
                  SizedBox(
                    height: 76,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _selectedFiles.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final file = _selectedFiles[index];
                        return ComposerAttachmentPreview(
                          file: file,
                          onRemove: widget.enabled && !widget.isGenerating
                              ? () => _removeFile(index)
                              : null,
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
                          tooltip: l10n.addAttachment,
                          onPressed:
                              widget.enabled &&
                                  !widget.isGenerating &&
                                  !_isPicking
                              ? _chooseAttachmentSource
                              : null,
                          icon: _isPicking
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add_rounded),
                          style: IconButton.styleFrom(
                            foregroundColor: colors.onSurfaceVariant,
                          ),
                        ),
                        if (widget.availableAtlTags.isNotEmpty)
                          PopupMenuButton<String>(
                            tooltip: l10n.atlTagsHelper,
                            enabled: widget.enabled && !widget.isGenerating,
                            icon: Icon(
                              Icons.sell_outlined,
                              size: 19,
                              color: colors.onSurfaceVariant,
                            ),
                            onSelected: _insertAtlTag,
                            itemBuilder: (_) => widget.availableAtlTags
                                .map(
                                  (tag) => PopupMenuItem<String>(
                                    value: tag,
                                    child: Text(tag),
                                  ),
                                )
                                .toList(),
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
                            decoration: InputDecoration(
                              hintText: l10n.messagePlaceholder,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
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
                                ? l10n.stopGeneration
                                : l10n.send,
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
                Center(
                  child: Text(
                    showDesktopHint
                        ? l10n.composerDesktopHint
                        : l10n.alphaDisclaimer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: colors.onSurfaceVariant.withValues(alpha: 0.78),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
