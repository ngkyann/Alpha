import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_season.dart';
import '../core/responsive.dart';
import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/ai_generation_config.dart';
import '../platform/clipboard_image.dart';
import '../services/attachment/models/attachment_input.dart';
import '../services/custom_shortcuts_service.dart';
import 'alpha_icons.dart';
import 'alpha_motion.dart';
import 'alpha_signature_icons.dart';
import 'animated_send_button.dart';
import 'attachment_preview.dart';
import 'composer_reference_pickers.dart';
import 'seasonal_ambient_overlay.dart';

class ComposerSubmission {
  final String text;
  final List<AttachmentInput> files;
  final List<ReferencedConversation> referencedChats;
  final String? memoryNote;

  const ComposerSubmission({
    required this.text,
    required this.files,
    this.referencedChats = const [],
    this.memoryNote,
  });
}

enum _TriggerKind { slashShortcut, atlTag }

class _ActiveTrigger {
  final _TriggerKind kind;
  final int startOffset;
  final int endOffset;
  final String query;

  const _ActiveTrigger({
    required this.kind,
    required this.startOffset,
    required this.endOffset,
    required this.query,
  });
}

class Composer extends StatefulWidget {
  static const int longPasteCharThreshold = 1500;
  static const int longPasteLineThreshold = 30;

  /// Returns true when pasted text is long enough to collapse into a temporary
  /// `.txt` attachment chip instead of flooding the composer input box.
  static bool shouldCollapseLongPaste(String text) {
    if (text.length >= longPasteCharThreshold) return true;
    var lines = 1;
    for (var i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) == 10) {
        lines++;
        if (lines >= longPasteLineThreshold) return true;
      }
    }
    return false;
  }

  final ValueChanged<ComposerSubmission> onSend;
  final VoidCallback? onStop;
  final bool isGenerating;
  final bool enabled;
  final String? initialText;
  final VoidCallback? onClearInitialText;
  final List<String> availableAtlTags;
  final List<PromptShortcut> promptShortcuts;
  final bool isDevMode;
  final bool isTemporaryChat;
  final AiGenerationConfig generationConfig;
  final VoidCallback? onOpenAiControls;
  final ValueChanged<String>? onTextChanged;
  final ValueChanged<bool>? onFocusChanged;
  final String? currentConversationId;

  const Composer({
    super.key,
    required this.onSend,
    this.onStop,
    this.isGenerating = false,
    this.enabled = true,
    this.initialText,
    this.onClearInitialText,
    this.availableAtlTags = const [],
    this.promptShortcuts = const [],
    this.isDevMode = false,
    this.isTemporaryChat = false,
    this.generationConfig = AiGenerationConfig.balanced,
    this.onOpenAiControls,
    this.onTextChanged,
    this.onFocusChanged,
    this.currentConversationId,
  });

  @override
  State<Composer> createState() => ComposerState();
}

class ComposerState extends State<Composer> {
  static final RegExp _whitespaceRegex = RegExp(r'\s');

  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _imagePicker = ImagePicker();
  final List<AttachmentInput> _selectedFiles = [];
  final List<ReferencedConversation> _referencedChats = [];

  bool _isPicking = false;
  bool _suppressDraftNotify = false;
  bool _handlingPaste = false;
  String _lastText = '';
  bool _lastCanSubmit = false;
  int _typingRevision = 0;
  int _launchRevision = 0;
  _TriggerKind? _lastTriggerKind;
  String? _lastTriggerQuery;

  bool get hasFocus => _focusNode.hasFocus;

  String get currentText => _controller.text;

  void focusInput() {
    if (mounted && widget.enabled) {
      _focusNode.requestFocus();
    }
  }

  bool get _canSubmit =>
      widget.enabled &&
      !widget.isGenerating &&
      (_controller.text.trim().isNotEmpty || _selectedFiles.isNotEmpty);

  bool get _supportsGallery =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  bool get _supportsCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final keys = HardwareKeyboard.instance;
    final primaryMod =
        defaultTargetPlatform == TargetPlatform.macOS
            ? keys.isMetaPressed
            : keys.isControlPressed;

    // Quick Ctrl+V / Cmd+V handler: paste image bytes directly as an attachment
    // or collapse overly long pasted text into a temporary `.txt` file.
    if (primaryMod &&
        !keys.isAltPressed &&
        event.logicalKey == LogicalKeyboardKey.keyV &&
        widget.enabled &&
        !widget.isGenerating) {
      unawaited(_handlePasteFromClipboard(fallbackInsertText: true));
      return KeyEventResult.handled;
    }

    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!isEnter) return KeyEventResult.ignored;

    if (!AppBreakpoints.supportsDesktopShortcuts(context)) {
      return KeyEventResult.ignored;
    }

    if (primaryMod && widget.isGenerating) {
      widget.onStop?.call();
      return KeyEventResult.handled;
    }

    if (keys.isShiftPressed) return KeyEventResult.ignored;

    if (!primaryMod && !keys.isAltPressed && !widget.isGenerating) {
      final composing = _controller.value.composing;
      if (composing.isValid && !composing.isCollapsed) {
        return KeyEventResult.ignored;
      }
      _submit();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _attachLongTextAsFile(String text) {
    final bytes = Uint8List.fromList(utf8.encode(text));
    final fileName = 'paste_${DateTime.now().millisecondsSinceEpoch}.txt';
    _addPickedFiles([
      AttachmentInput(
        name: fileName,
        path: '',
        size: bytes.length,
        bytes: bytes,
      ),
    ]);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            _localized(
              'Đã nén văn bản dài thành tệp tạm.',
              'Long text saved as temp file.',
            ),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _insertTextAtSelection(String snippet) {
    final value = _controller.value;
    final sel = value.selection;
    final start = sel.isValid
        ? sel.start.clamp(0, value.text.length)
        : value.text.length;
    final end = sel.isValid
        ? sel.end.clamp(0, value.text.length)
        : value.text.length;
    final nextText = value.text.replaceRange(start, end, snippet);
    _controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + snippet.length),
    );
  }

  Future<void> _handlePasteFromClipboard({
    bool fallbackInsertText = false,
  }) async {
    if (_handlingPaste || !mounted || !widget.enabled) return;
    _handlingPaste = true;
    try {
      final image = await ClipboardImageBridge.readImage();
      if (!mounted) return;
      if (image != null) {
        _addPickedFiles([
          AttachmentInput(
            name: image.name,
            path: '',
            size: image.bytes.length,
            bytes: image.bytes,
          ),
        ]);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(_localized('Đã dán ảnh.', 'Image pasted.')),
              duration: const Duration(seconds: 1),
            ),
          );
        return;
      }

      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final pastedText = data?.text ?? '';
      if (pastedText.isEmpty) return;

      if (Composer.shouldCollapseLongPaste(pastedText)) {
        _attachLongTextAsFile(pastedText);
        return;
      }

      if (fallbackInsertText) {
        _insertTextAtSelection(pastedText);
      }
    } finally {
      _handlingPaste = false;
    }
  }

  void _handleKeyboardInsertedContent(KeyboardInsertedContent content) {
    final data = content.data;
    if (data == null || data.isEmpty || !mounted || !widget.enabled) return;
    final mime = content.mimeType.toLowerCase();
    final ext = switch (mime) {
      'image/jpeg' || 'image/jpg' => 'jpg',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      _ => 'png',
    };
    _addPickedFiles([
      AttachmentInput(
        name: 'insert_${DateTime.now().millisecondsSinceEpoch}.$ext',
        path: '',
        size: data.length,
        bytes: data,
      ),
    ]);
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

  void setText(String text, {bool requestFocus = false}) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (requestFocus) {
      _focusNode.requestFocus();
    }
  }

  /// Restores a per-conversation draft without forcibly stealing keyboard focus.
  void setDraftText(String text) {
    if (_controller.text == text) return;
    _suppressDraftNotify = true;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _suppressDraftNotify = false;
  }

  void _onChanged() {
    final text = _controller.text;
    // Detect large pastes done via mouse right-click or mobile long-press
    // (where Ctrl+V does not fire) and collapse into a temp `.txt` attachment.
    if (!_suppressDraftNotify &&
        !_handlingPaste &&
        text.length > _lastText.length) {
      final delta = text.length - _lastText.length;
      if (delta >= 120) {
        final inserted = _extractInserted(text, _lastText);
        if (Composer.shouldCollapseLongPaste(inserted)) {
          _suppressDraftNotify = true;
          final restore = _lastText;
          _controller.value = TextEditingValue(
            text: restore,
            selection: TextSelection.collapsed(offset: restore.length),
          );
          _suppressDraftNotify = false;
          _attachLongTextAsFile(inserted);
          return;
        }
      }
    }
    if (!_suppressDraftNotify && text != _lastText) {
      widget.onTextChanged?.call(text);
    }
    final canSubmit = _canSubmit;
    final trigger = _detectActiveTrigger();
    final needsRebuild =
        text != _lastText ||
        canSubmit != _lastCanSubmit ||
        trigger?.kind != _lastTriggerKind ||
        trigger?.query != _lastTriggerQuery;
    if (!_suppressDraftNotify && text != _lastText && text.trim().isNotEmpty) {
      _typingRevision++;
    }
    _lastText = text;
    _lastCanSubmit = canSubmit;
    _lastTriggerKind = trigger?.kind;
    _lastTriggerQuery = trigger?.query;
    if (needsRebuild && mounted) setState(() {});
  }

  static String _extractInserted(String next, String prev) {
    if (prev.isEmpty) return next;
    var prefix = 0;
    final minLen = next.length < prev.length ? next.length : prev.length;
    while (prefix < minLen &&
        next.codeUnitAt(prefix) == prev.codeUnitAt(prefix)) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < (minLen - prefix) &&
        next.codeUnitAt(next.length - 1 - suffix) ==
            prev.codeUnitAt(prev.length - 1 - suffix)) {
      suffix++;
    }
    final end = next.length - suffix;
    if (end <= prefix) return '';
    return next.substring(prefix, end);
  }

  void _onFocusChanged() {
    widget.onFocusChanged?.call(_focusNode.hasFocus);
    if (mounted) setState(() {});
  }

  String _localized(String vi, String en) {
    return Localizations.localeOf(context).languageCode == 'vi' ? vi : en;
  }

  _ActiveTrigger? _detectActiveTrigger() {
    final text = _controller.text;
    final sel = _controller.selection;
    final cursor = sel.isValid ? sel.extentOffset : text.length;
    if (cursor <= 0 || cursor > text.length) return null;

    final beforeCursor = text.substring(0, cursor);

    // Check `[` ATL tag trigger (Dev Mode only).
    if (widget.isDevMode && widget.availableAtlTags.isNotEmpty) {
      final openBracket = beforeCursor.lastIndexOf('[');
      if (openBracket >= 0) {
        final slice = beforeCursor.substring(openBracket + 1);
        if (!slice.contains(']') && !slice.contains('\n')) {
          return _ActiveTrigger(
            kind: _TriggerKind.atlTag,
            startOffset: openBracket,
            endOffset: cursor,
            query: slice.trim().toLowerCase(),
          );
        }
      }
    }

    // Check `/` shortcut command trigger (at start of line or after whitespace).
    final slashIdx = beforeCursor.lastIndexOf('/');
    if (slashIdx >= 0) {
      final validBoundary =
          slashIdx == 0 ||
          _whitespaceRegex.hasMatch(beforeCursor[slashIdx - 1]);
      if (validBoundary) {
        final slice = beforeCursor.substring(slashIdx + 1);
        if (!slice.contains(_whitespaceRegex)) {
          return _ActiveTrigger(
            kind: _TriggerKind.slashShortcut,
            startOffset: slashIdx,
            endOffset: cursor,
            query: slice.toLowerCase(),
          );
        }
      }
    }

    return null;
  }

  void _replaceTriggerRange(_ActiveTrigger trigger, String replacement) {
    final text = _controller.text;
    final nextText =
        text.substring(0, trigger.startOffset) +
        replacement +
        text.substring(trigger.endOffset);
    final nextOffset = trigger.startOffset + replacement.length;
    _controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextOffset),
    );
    _focusNode.requestFocus();
  }

  void _applyShortcutSuggestion(
    _ActiveTrigger trigger,
    PromptShortcut shortcut,
  ) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    if (shortcut.template.contains('{{input}}')) {
      _replaceTriggerRange(trigger, '${shortcut.trigger} ');
      return;
    }
    final expanded = CustomShortcutsService.applyLocalized(
      shortcut,
      '',
      isVi: isVi,
    );
    _replaceTriggerRange(trigger, expanded);
  }

  void _applyAtlSuggestion(_ActiveTrigger trigger, String rawTag) {
    final cleaned = rawTag.trim();
    final withBrackets = cleaned.startsWith('[') && cleaned.endsWith(']')
        ? cleaned
        : '[${cleaned.replaceAll('[', '').replaceAll(']', '')}]';
    _replaceTriggerRange(trigger, '$withBrackets ');
  }

  Future<void> _chooseAttachmentSource() async {
    if (!widget.enabled || widget.isGenerating || _isPicking) return;

    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final source = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_supportsCamera)
                ListTile(
                  key: const ValueKey('composer-attach-camera'),
                  leading: const AlphaIcon(AlphaIcons.camera),
                  title: Text(_localized('Chụp ảnh', 'Take Photo')),
                  onTap: () => Navigator.pop(sheetContext, 'camera'),
                ),
              if (_supportsGallery)
                ListTile(
                  key: const ValueKey('composer-attach-gallery'),
                  leading: const AlphaIcon(AlphaIcons.gallery),
                  title: Text(
                    _localized('Chọn ảnh từ thư viện', 'Choose Photos'),
                  ),
                  onTap: () => Navigator.pop(sheetContext, 'gallery'),
                ),
              ListTile(
                key: const ValueKey('composer-attach-files'),
                leading: const AlphaIcon(AlphaIcons.attach),
                title: Text(l10n.addAttachment),
                onTap: () => Navigator.pop(sheetContext, 'files'),
              ),
              const Divider(height: 8, indent: 16, endIndent: 16),
              ListTile(
                key: const ValueKey('composer-attach-paste'),
                leading: const AlphaIcon(AlphaIcons.copy),
                title: Text(
                  isVi ? 'Dán từ bộ nhớ tạm' : 'Paste from clipboard',
                ),
                onTap: () => Navigator.pop(sheetContext, 'paste'),
              ),
              ListTile(
                key: const ValueKey('composer-attach-storage'),
                leading: const AlphaIcon(AlphaIcons.storage),
                title: Text(
                  isVi ? 'Thêm từ Lưu trữ' : 'Add from Storage',
                ),
                subtitle: Text(
                  isVi ? 'Dùng lại tệp đã lưu.' : 'Reuse saved files.',
                ),
                onTap: () => Navigator.pop(sheetContext, 'storage'),
              ),
              ListTile(
                key: const ValueKey('composer-attach-chat-ref'),
                leading: const AlphaIcon(AlphaIcons.chatBubble),
                title: Text(
                  isVi ? 'Tham chiếu đoạn chat khác' : 'Reference Another Chat',
                ),
                subtitle: Text(
                  isVi ? 'Trích ngữ cảnh chỉ đọc.' : 'Read-only context.',
                ),
                onTap: () => Navigator.pop(sheetContext, 'chat_ref'),
              ),
              ListTile(
                key: const ValueKey('composer-attach-link'),
                leading: const AlphaIcon(AlphaIcons.link),
                title: Text(
                  isVi ? 'Chèn Link nhanh' : 'Insert Quick Link',
                ),
                onTap: () => Navigator.pop(sheetContext, 'link'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );

    if (!mounted) return;
    if (source == 'paste') {
      await _handlePasteFromClipboard(fallbackInsertText: true);
    } else if (source == 'camera') {
      await _captureCameraPhoto();
    } else if (source == 'gallery') {
      await _pickGalleryImages();
    } else if (source == 'files') {
      await pickFiles();
    } else if (source == 'storage') {
      final picked = await showStorageAttachmentPicker(context);
      if (picked != null && mounted) _addPickedFiles([picked]);
    } else if (source == 'chat_ref') {
      final picked = await showConversationReferencePicker(
        context,
        excludeConversationId: widget.currentConversationId,
      );
      if (picked != null && mounted) {
        setState(() {
          if (!_referencedChats.any(
            (r) => r.conversationId == picked.conversationId,
          )) {
            _referencedChats.add(picked);
          }
        });
      }
    } else if (source == 'link') {
      final picked = await showModuleLinkPicker(context);
      if (picked != null && mounted) {
        final insertion = '[${picked.name}](${picked.url})';
        final existing = _controller.text;
        final next = existing.trim().isEmpty
            ? insertion
            : '$existing${existing.endsWith(' ') ? '' : ' '}$insertion';
        setText('$next ');
      }
    }
  }

  /// Public method used by the Ctrl+U shortcut to open the file picker.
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

  Future<void> _captureCameraPhoto() async {
    if (!widget.enabled || widget.isGenerating || _isPicking) return;
    setState(() => _isPicking = true);

    try {
      final photo = await _imagePicker.pickImage(source: ImageSource.camera);
      if (!mounted || photo == null) return;

      if (kIsWeb || photo.path.isEmpty) {
        final bytes = await photo.readAsBytes();
        if (bytes.isEmpty) return;
        _addPickedFiles([
          AttachmentInput(
            name: photo.name,
            path: '',
            size: bytes.length,
            bytes: bytes,
          ),
        ]);
      } else {
        final size = await photo.length();
        _addPickedFiles([
          AttachmentInput(name: photo.name, path: photo.path, size: size),
        ]);
      }
    } catch (error, stackTrace) {
      debugPrint('[Composer] Camera capture error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _localized(
                'Không thể mở máy ảnh trên thiết bị này.',
                'Could not open camera on this device.',
              ),
            ),
          ),
        );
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

  void _submit() {
    if (!_canSubmit) return;

    var rawText = _controller.text.trim();
    String? memoryNote;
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
      if (matched.id == 'builtin_memory' && argText.isNotEmpty) {
        memoryNote = argText;
      }
      rawText = CustomShortcutsService.applyLocalized(
        matched,
        argText,
        isVi: isVi,
      );
    }

    final submission = ComposerSubmission(
      text: rawText,
      files: List<AttachmentInput>.unmodifiable(_selectedFiles),
      referencedChats: List<ReferencedConversation>.unmodifiable(
        _referencedChats,
      ),
      memoryNote: memoryNote,
    );

    _controller.clear();
    _launchRevision++;
    SeasonalEffectsController.instance.triggerComposerMelt();
    setState(() {
      _selectedFiles.clear();
      _referencedChats.clear();
    });
    widget.onSend(submission);
  }

  Widget _buildTriggerPopup(BuildContext context, _ActiveTrigger trigger) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    if (trigger.kind == _TriggerKind.slashShortcut) {
      final matches = widget.promptShortcuts
          .where((s) {
            if (!s.enabled) return false;
            if (trigger.query.isEmpty) return true;
            final trig = s.trigger.toLowerCase().replaceFirst('/', '');
            final title = CustomShortcutsService.displayTitle(
              s,
              isVi: isVi,
            ).toLowerCase();
            return trig.contains(trigger.query) ||
                title.contains(trigger.query);
          })
          .take(6)
          .toList(growable: false);

      if (matches.isEmpty) return const SizedBox.shrink();

      return _SuggestionCard(
        key: const ValueKey('composer-slash-popup'),
        colors: colors,
        children: [
          for (final shortcut in matches)
            ListTile(
              dense: true,
              leading: AlphaIcon(
                AlphaIcons.bolt,
                size: 18,
                color: colors.primary,
              ),
              title: Text(
                shortcut.trigger,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                CustomShortcutsService.displayTitle(shortcut, isVi: isVi),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
              onTap: () => _applyShortcutSuggestion(trigger, shortcut),
            ),
        ],
      );
    }

    // ATL tag popup (Dev Mode only).
    final tagMatches = widget.availableAtlTags
        .where((tag) {
          if (trigger.query.isEmpty) return true;
          return tag.toLowerCase().contains(trigger.query);
        })
        .take(8)
        .toList(growable: false);

    if (tagMatches.isEmpty) return const SizedBox.shrink();

    return _SuggestionCard(
      key: const ValueKey('composer-atl-popup'),
      colors: colors,
      children: [
        for (final tag in tagMatches)
          ListTile(
            dense: true,
            leading: AlphaIcon(
              AlphaIcons.tag,
              size: 17,
              color: colors.primary,
            ),
            title: Text(
              tag,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: () => _applyAtlSuggestion(trigger, tag),
          ),
      ],
    );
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
    final activeTrigger = _detectActiveTrigger();
    final hasAiOverrides = widget.generationConfig.hasOverrides;
    const tempAmber = Color(0xFFD97706);
    final isDark = theme.brightness == Brightness.dark;
    final accentColor = widget.isTemporaryChat ? tempAmber : colors.primary;

    final visualStyle = ThemeVisualStyle.forMode(
      ThemeManager().effectiveThemeMode,
    );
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
                if (activeTrigger != null) ...[
                  AlphaReveal(
                    key: ValueKey('trigger-${activeTrigger.kind.name}'),
                    duration: AlphaMotion.fast,
                    beginOffset: const Offset(0, 0.08),
                    child: _buildTriggerPopup(context, activeTrigger),
                  ),
                  const SizedBox(height: 6),
                ],
                if (_referencedChats.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < _referencedChats.length; i++)
                          InputChip(
                            key: ValueKey(
                              'ref-chip-${_referencedChats[i].conversationId}',
                            ),
                            avatar: const AlphaIcon(
                              AlphaIcons.chatBubble,
                              size: 15,
                            ),
                            label: Text(
                              _referencedChats[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onDeleted: widget.enabled && !widget.isGenerating
                                ? () => setState(
                                    () => _referencedChats.removeAt(i),
                                  )
                                : null,
                          ),
                      ],
                    ),
                  ),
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
                ListenableBuilder(
                  listenable: Listenable.merge([
                    ThemeManager().seasonalEffectsEnabled,
                    ThemeManager().themeMode,
                    ThemeManager().previewThemeMode,
                  ]),
                  builder: (_, _) {
                    final tm = ThemeManager();
                    final isWinterFrost =
                        tm.seasonalEffectsEnabled.value &&
                        tm.effectiveThemeMode == AppThemeMode.seasonal &&
                        tm.activeSeason() == AppSeason.winter;
                    if (!isWinterFrost) return const SizedBox.shrink();
                    return ValueListenableBuilder<double>(
                      valueListenable:
                          SeasonalEffectsController.instance.composerFrostLevel,
                      builder: (_, frostLevel, _) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        child: IgnorePointer(
                          child: SizedBox(
                            key: const ValueKey('composer-winter-frost'),
                            width: double.infinity,
                            height: (2.0 + frostLevel * 12.0).clamp(
                              2.0,
                              14.0,
                            ),
                            child: CustomPaint(
                              painter: ComposerFrostPainter(
                                frostLevel: frostLevel,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                AnimatedContainer(
                  key: const ValueKey('composer-container'),
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
                  decoration: BoxDecoration(
                    color: widget.isTemporaryChat
                        ? Color.alphaBlend(
                            tempAmber.withValues(alpha: isDark ? 0.08 : 0.045),
                            colors.surface,
                          )
                        : colors.surface,
                    borderRadius: BorderRadius.circular(
                      (visualStyle.inputRadius + 2).clamp(4.0, 24.0),
                    ),
                    border: Border.all(
                      color: widget.isTemporaryChat
                          ? tempAmber.withValues(
                              alpha: _focusNode.hasFocus ? 0.92 : 0.6,
                            )
                          : (_focusNode.hasFocus || _canSubmit
                                ? colors.primary.withValues(
                                    alpha: _canSubmit ? 0.9 : 0.72,
                                  )
                                : colors.outlineVariant),
                      width: widget.isTemporaryChat
                          ? 1.4
                          : visualStyle.borderWidth,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: widget.isTemporaryChat
                            ? tempAmber.withValues(alpha: isDark ? 0.18 : 0.11)
                            : (_focusNode.hasFocus || _canSubmit
                                  ? colors.primary.withValues(
                                      alpha: isDark ? 0.16 : 0.09,
                                    )
                                  : Colors.black.withValues(
                                      alpha: isDark ? 0.12 : 0.045,
                                    )),
                        blurRadius: _focusNode.hasFocus || _canSubmit ? 22 : 18,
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
                          key: const ValueKey('composer-attach-btn'),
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
                              : const AlphaIcon(AlphaIcons.add),
                          style: IconButton.styleFrom(
                            foregroundColor: colors.onSurfaceVariant,
                          ),
                        ),
                        if (widget.onOpenAiControls != null)
                          IconButton(
                            key: const ValueKey('composer-ai-controls-btn'),
                            tooltip: _localized('Điều chỉnh AI', 'AI Controls'),
                            onPressed: widget.enabled && !widget.isGenerating
                                ? widget.onOpenAiControls
                                : null,
                            icon: Badge(
                              isLabelVisible: hasAiOverrides,
                              smallSize: 7,
                              backgroundColor: colors.primary,
                              child: AlphaSignatureIcon.aiControls(
                                size: 20,
                                color: hasAiOverrides
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        Expanded(
                          child: TapRegion(
                            onTapOutside: (_) {
                              if (_focusNode.hasFocus) {
                                _focusNode.unfocus();
                              }
                            },
                            child: TextField(
                              key: const ValueKey('composer-input'),
                              controller: _controller,
                              focusNode: _focusNode,
                              autofocus: false,
                              minLines: 1,
                              maxLines: 6,
                              enabled: widget.enabled,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              contentInsertionConfiguration:
                                  ContentInsertionConfiguration(
                                    allowedMimeTypes: const [
                                      'image/png',
                                      'image/jpeg',
                                      'image/webp',
                                      'image/gif',
                                    ],
                                    onContentInserted:
                                        _handleKeyboardInsertedContent,
                                  ),
                              decoration: InputDecoration(
                                hintText: widget.isTemporaryChat
                                    ? _localized(
                                        'Nhắn tin tạm thời...',
                                        'Message Alpha temporarily...',
                                      )
                                    : l10n.messagePlaceholder,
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
                        ),
                        const SizedBox(width: 4),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 1),
                          child: AnimatedSendButton(
                            key: const ValueKey('composer-send-btn'),
                            canSubmit: _canSubmit,
                            isGenerating: widget.isGenerating,
                            isFocused: _focusNode.hasFocus,
                            accentColor: accentColor,
                            foregroundColor: widget.isTemporaryChat
                                ? Colors.white
                                : colors.onPrimary,
                            tooltip: widget.isGenerating
                                ? l10n.stopGeneration
                                : l10n.send,
                            typingRevision: _typingRevision,
                            launchRevision: _launchRevision,
                            borderRadius: visualStyle.buttonRadius,
                            onPressed: widget.isGenerating
                                ? widget.onStop
                                : (_canSubmit ? _submit : null),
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

class _SuggestionCard extends StatelessWidget {
  final ColorScheme colors;
  final List<Widget> children;

  const _SuggestionCard({
    super.key,
    required this.colors,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 220),
      child: Material(
        color: colors.surface,
        elevation: 6,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        ),
      ),
    );
  }
}
