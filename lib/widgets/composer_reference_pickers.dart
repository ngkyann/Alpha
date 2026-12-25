import 'package:flutter/material.dart';

import '../models/module_link.dart';
import '../platform/file_bridge.dart';
import '../services/attachment/models/attachment_input.dart';
import '../services/context_compression_service.dart';
import '../services/database_service.dart';
import '../services/module_link_service.dart';
import '../services/storage_service.dart';
import 'alpha_icons.dart';
import 'attachment_preview.dart';

/// Read-only context excerpt borrowed from another conversation without editing
/// or merging the source conversation.
class ReferencedConversation {
  final String conversationId;
  final String title;
  final String summaryContext;

  const ReferencedConversation({
    required this.conversationId,
    required this.title,
    required this.summaryContext,
  });
}

/// Lets the user pick an existing image or file from global Storage by reference
/// so sending never duplicates disk space.
Future<AttachmentInput?> showStorageAttachmentPicker(
  BuildContext context, {
  StorageService? storageService,
}) {
  return showDialog<AttachmentInput>(
    context: context,
    builder: (_) => _StorageAttachmentPickerDialog(
      storageService: storageService ?? StorageService(),
    ),
  );
}

class _StorageAttachmentPickerDialog extends StatefulWidget {
  final StorageService storageService;

  const _StorageAttachmentPickerDialog({required this.storageService});

  @override
  State<_StorageAttachmentPickerDialog> createState() =>
      _StorageAttachmentPickerDialogState();
}

class _StorageAttachmentPickerDialogState
    extends State<_StorageAttachmentPickerDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  StorageSnapshot? _snapshot;
  bool _loading = true;

  bool get _isVi => Localizations.localeOf(context).languageCode == 'vi';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final snap = await widget.storageService.loadSnapshot();
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _selectEntry(StorageAttachmentEntry entry) {
    final att = entry.attachment;
    Navigator.of(context).pop(
      AttachmentInput(
        name: att.name,
        path: att.path,
        size: entry.bytesSize > 0 ? entry.bytesSize : att.size,
        isExistingReference: true,
        existingMimeType: att.mimeType,
        existingInlineData: att.inlineData,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final snap = _snapshot;
    final maxDialogH = (MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom -
            160)
        .clamp(160.0, 360.0);
    return AlertDialog(
      key: const ValueKey('storage-ref-picker-dialog'),
      title: Text(_isVi ? 'Chọn từ Lưu trữ' : 'Pick from Storage'),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 480, maxHeight: maxDialogH),
        child: SizedBox(
          width: 480,
          height: maxDialogH,
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  TabBar(
                    controller: _tabController,
                    tabs: [
                      Tab(text: _isVi ? 'Ảnh (${snap?.images.length ?? 0})' : 'Images (${snap?.images.length ?? 0})'),
                      Tab(text: _isVi ? 'Thư mục (${snap?.files.length ?? 0})' : 'Files (${snap?.files.length ?? 0})'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildList(snap?.images ?? const [], isImage: true, colors: colors),
                        _buildList(snap?.files ?? const [], isImage: false, colors: colors),
                      ],
                    ),
                  ),
                ],
              ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_isVi ? 'Đóng' : 'Close'),
        ),
      ],
    );
  }

  Widget _buildList(
    List<StorageAttachmentEntry> items, {
    required bool isImage,
    required ColorScheme colors,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          _isVi
              ? (isImage ? 'Chưa có ảnh trong Lưu trữ.' : 'Chưa có tệp trong Lưu trữ.')
              : (isImage ? 'No images in Storage.' : 'No files in Storage.'),
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      );
    }

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (_, index) {
        final entry = items[index];
        return ListTile(
          key: ValueKey('storage-pick-${entry.attachment.id}'),
          leading: isImage
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: FileBridge.buildImage(
                    path: entry.attachment.path,
                    inlineBase64: entry.attachment.inlineData,
                    width: 40,
                    height: 40,
                    cacheWidth: 80,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const AlphaIcon(AlphaIcons.image, size: 22),
                  ),
                )
              : AlphaIcon(
                  AttachmentUiUtils.iconForName(entry.attachment.name),
                  size: 24,
                  color: colors.primary,
                ),
          title: Text(
            entry.attachment.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${StorageService.formatBytes(entry.bytesSize)} • ${entry.primaryConversationTitle}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => _selectEntry(entry),
        );
      },
    );
  }
}

/// Lets the user reference another conversation as read-only context for the
/// current message without altering or merging the source conversation.
Future<ReferencedConversation?> showConversationReferencePicker(
  BuildContext context, {
  String? excludeConversationId,
  DatabaseService? databaseService,
}) {
  return showDialog<ReferencedConversation>(
    context: context,
    builder: (_) => _ConversationReferencePickerDialog(
      excludeConversationId: excludeConversationId,
      databaseService: databaseService ?? DatabaseService(),
    ),
  );
}

class _ConversationReferencePickerDialog extends StatefulWidget {
  final String? excludeConversationId;
  final DatabaseService databaseService;

  const _ConversationReferencePickerDialog({
    this.excludeConversationId,
    required this.databaseService,
  });

  @override
  State<_ConversationReferencePickerDialog> createState() =>
      _ConversationReferencePickerDialogState();
}

class _ConversationReferencePickerDialogState
    extends State<_ConversationReferencePickerDialog> {
  final _searchCtrl = TextEditingController();
  final _compressor = ContextCompressionService();
  List<dynamic> _conversations = const [];
  bool _loading = true;
  bool _summarizing = false;

  bool get _isVi => Localizations.localeOf(context).languageCode == 'vi';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final all = await widget.databaseService.getConversations(
        includeArchived: true,
      );
      if (!mounted) return;
      setState(() {
        _conversations = all
            .where((c) => c.id != widget.excludeConversationId)
            .toList(growable: false);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _pickConversation(dynamic conv) async {
    if (_summarizing) return;
    setState(() => _summarizing = true);
    try {
      final msgs = await widget.databaseService.getMessages(conv.id as String);
      final summary = await _compressor.buildBranchSummary(
        source: conv,
        priorMessages: msgs,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        ReferencedConversation(
          conversationId: conv.id as String,
          title: conv.title as String,
          summaryContext: summary.trim().isNotEmpty
              ? summary.trim()
              : (conv.title as String),
        ),
      );
    } finally {
      if (mounted) setState(() => _summarizing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = _conversations.where((c) {
      if (query.isEmpty) return true;
      return (c.title as String).toLowerCase().contains(query);
    }).toList(growable: false);

    final maxDialogH = (MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom -
            160)
        .clamp(160.0, 360.0);
    return AlertDialog(
      key: const ValueKey('chat-ref-picker-dialog'),
      title: Text(_isVi ? 'Tham chiếu đoạn chat khác' : 'Reference a Chat'),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 460, maxHeight: maxDialogH),
        child: SizedBox(
          width: 460,
          height: maxDialogH,
          child: _loading || _summarizing
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: _isVi
                          ? 'Tìm cuộc trò chuyện...'
                          : 'Search conversations...',
                      prefixIcon: const AlphaIcon(AlphaIcons.search, size: 18),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              _isVi
                                  ? 'Không có cuộc trò chuyện khác.'
                                  : 'No other conversations found.',
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 4),
                            itemBuilder: (_, index) {
                              final conv = filtered[index];
                              return ListTile(
                                key: ValueKey('chat-ref-item-${conv.id}'),
                                leading: const AlphaIcon(
                                  AlphaIcons.chatBubble,
                                  size: 20,
                                ),
                                title: Text(
                                  conv.title as String,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () => _pickConversation(conv),
                              );
                            },
                          ),
                  ),
                ],
              ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_isVi ? 'Đóng' : 'Close'),
        ),
      ],
    );
  }
}

/// Lets the user quickly insert a saved `Module → Link` bookmark into Composer.
Future<ModuleLink?> showModuleLinkPicker(
  BuildContext context, {
  ModuleLinkService? linkService,
}) {
  return showDialog<ModuleLink>(
    context: context,
    builder: (_) => _ModuleLinkPickerDialog(
      linkService: linkService ?? ModuleLinkService(),
    ),
  );
}

class _ModuleLinkPickerDialog extends StatefulWidget {
  final ModuleLinkService linkService;

  const _ModuleLinkPickerDialog({required this.linkService});

  @override
  State<_ModuleLinkPickerDialog> createState() =>
      _ModuleLinkPickerDialogState();
}

class _ModuleLinkPickerDialogState extends State<_ModuleLinkPickerDialog> {
  List<ModuleLink> _links = const [];
  bool _loading = true;

  bool get _isVi => Localizations.localeOf(context).languageCode == 'vi';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.linkService.loadSavedLinks();
      if (!mounted) return;
      setState(() {
        _links = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final maxDialogH = (MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom -
            160)
        .clamp(140.0, 280.0);
    return AlertDialog(
      key: const ValueKey('module-link-picker-dialog'),
      title: Text(_isVi ? 'Chèn Link nhanh' : 'Insert Quick Link'),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 420, maxHeight: maxDialogH),
        child: SizedBox(
          width: 420,
          height: maxDialogH,
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _links.isEmpty
            ? Center(
                child: Text(
                  _isVi
                      ? 'Chưa có liên kết nào trong Module → Link.'
                      : 'No saved links in Module → Link yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              )
            : ListView.separated(
                itemCount: _links.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (_, index) {
                  final link = _links[index];
                  return ListTile(
                    key: ValueKey('pick-link-${link.id}'),
                    leading: AlphaIcon(link.icon, size: 20, color: colors.primary),
                    title: Text(
                      link.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      link.hostLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.of(context).pop(link),
                  );
                },
              ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_isVi ? 'Đóng' : 'Close'),
        ),
      ],
    );
  }
}
