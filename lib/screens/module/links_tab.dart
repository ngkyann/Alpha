import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/module_link.dart';
import '../../services/module_link_service.dart';
import '../../widgets/alpha_icons.dart';
import '../../widgets/alpha_motion.dart';

/// Module → Link tab (quick `http`/`https` connectors without fake OAuth).
class ModuleLinksTab extends StatefulWidget {
  final ModuleLinkService? linkService;

  const ModuleLinksTab({
    super.key,
    this.linkService,
  });

  @override
  State<ModuleLinksTab> createState() => ModuleLinksTabState();
}

class ModuleLinksTabState extends State<ModuleLinksTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final ModuleLinkService _linkService;
  final _searchController = TextEditingController();
  List<ModuleLink> _saved = const [];
  bool _loading = true;

  bool get _isVi => Localizations.localeOf(context).languageCode == 'vi';

  @override
  void initState() {
    super.initState();
    _linkService = widget.linkService ?? ModuleLinkService();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _linkService.loadSavedLinks();
    if (!mounted) return;
    setState(() {
      _saved = items;
      _loading = false;
    });
  }

  /// Exposed so the Module AppBar `+` button can open the dialog directly.
  Future<void> openAddDialog([ModuleLink? editing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ModuleLinkDialog(
        editing: editing,
        isVi: _isVi,
        linkService: _linkService,
      ),
    );
    if (saved == true) {
      await _load();
    }
  }

  Future<void> _openExternal(ModuleLink link) async {
    try {
      final normalized = ModuleLinkService.normalizeAndValidateUrl(link.url);
      final uri = Uri.parse(normalized);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isVi ? 'Không thể mở liên kết này.' : 'Could not open this link.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> _copyLink(ModuleLink link) async {
    await Clipboard.setData(ClipboardData(text: link.url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isVi ? 'Đã sao chép ${link.url}' : 'Copied ${link.url}',
        ),
      ),
    );
  }

  Future<void> _togglePin(ModuleLink link) async {
    try {
      await _linkService.togglePin(link.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> _deleteLink(ModuleLink link) async {
    try {
      await _linkService.deleteLink(link.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> _addPreset(ModuleLink preset) async {
    try {
      await _linkService.addPreset(preset);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final query = _searchController.text.trim().toLowerCase();
    bool matches(ModuleLink l) {
      if (query.isEmpty) return true;
      return l.name.toLowerCase().contains(query) ||
          l.url.toLowerCase().contains(query) ||
          l.note.toLowerCase().contains(query);
    }

    final savedIds = _saved.map((e) => e.id).toSet();
    final filteredSaved = _saved.where(matches).toList(growable: false);
    final suggestions = ModuleLinkService.presets
        .where((p) => !savedIds.contains(p.id) && matches(p))
        .toList(growable: false);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 940),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: TextField(
                    key: const ValueKey('module-links-search'),
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: _isVi
                          ? 'Tìm liên kết...'
                          : 'Search links...',
                      prefixIcon: const AlphaIcon(AlphaIcons.search, size: 18),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const AlphaIcon(AlphaIcons.close, size: 16),
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
                FilledButton.tonalIcon(
                  key: const ValueKey('module-add-link-btn'),
                  onPressed: () => openAddDialog(),
                  icon: const AlphaIcon(AlphaIcons.add, size: 17),
                  label: Text(_isVi ? 'Thêm liên kết' : 'Add link'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _isVi
                  ? 'Liên kết nhanh do bạn tự nhập và lưu cục bộ (chỉ hỗ trợ http/https).'
                  : 'User-managed quick links stored locally (http/https only).',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _isVi
                  ? 'Đã thêm (${filteredSaved.length})'
                  : 'Added (${filteredSaved.length})',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (filteredSaved.isEmpty)
              Card(
                elevation: 0,
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _isVi
                        ? 'Chưa có liên kết nào được thêm. Chọn từ gợi ý bên dưới hoặc bấm "Thêm liên kết".'
                        : 'No saved links yet. Pick a suggestion below or tap "Add link".',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (var i = 0; i < filteredSaved.length; i++) ...[
                AlphaReveal(
                  duration: i < 5
                      ? AlphaMotion.normal + Duration(milliseconds: i * 20)
                      : AlphaMotion.fast,
                  child: _buildSavedLinkCard(context, filteredSaved[i]),
                ),
                const SizedBox(height: 8),
              ],
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                _isVi ? 'Gợi ý phổ biến' : 'Suggestions',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final twoCols = constraints.maxWidth >= 600;
                  final itemWidth = twoCols
                      ? (constraints.maxWidth - 10) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final preset in suggestions)
                        SizedBox(
                          width: itemWidth,
                          child: _buildPresetTile(context, preset),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSavedLinkCard(BuildContext context, ModuleLink link) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      key: ValueKey('saved-link-${link.id}'),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _openExternal(link),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: AlphaIcon(
                        link.icon,
                        size: 19,
                        color: colors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                link.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (link.pinned) ...[
                              const SizedBox(width: 6),
                              AlphaIcon(
                                AlphaIcons.pin,
                                size: 14,
                                color: colors.primary,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          link.note.isNotEmpty
                              ? '${link.hostLabel} • ${link.note}'
                              : link.hostLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _isVi ? 'Mở liên kết' : 'Open link',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _openExternal(link),
                    icon: const AlphaIcon(AlphaIcons.openInNew, size: 18),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: _isVi ? 'Sao chép URL' : 'Copy URL',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _copyLink(link),
                  icon: const AlphaIcon(AlphaIcons.copy, size: 17),
                ),
                IconButton(
                  key: ValueKey('pin-link-${link.id}'),
                  tooltip: link.pinned
                      ? (_isVi ? 'Bỏ ghim' : 'Unpin')
                      : (_isVi ? 'Ghim' : 'Pin'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _togglePin(link),
                  icon: AlphaIcon(
                    link.pinned ? AlphaIcons.pinOff : AlphaIcons.pin,
                    size: 17,
                  ),
                ),
                IconButton(
                  key: ValueKey('edit-link-${link.id}'),
                  tooltip: _isVi ? 'Sửa' : 'Edit',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => openAddDialog(link),
                  icon: const AlphaIcon(AlphaIcons.edit, size: 17),
                ),
                IconButton(
                  key: ValueKey('delete-link-${link.id}'),
                  tooltip: _isVi ? 'Xóa' : 'Delete',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _deleteLink(link),
                  icon: AlphaIcon(
                    AlphaIcons.delete,
                    size: 17,
                    color: colors.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetTile(BuildContext context, ModuleLink preset) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      key: ValueKey('preset-link-${preset.id}'),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: ListTile(
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: AlphaIcon(
              preset.icon,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        title: Text(
          preset.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          preset.hostLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall,
        ),
        trailing: IconButton(
          key: ValueKey('add-preset-${preset.id}'),
          tooltip: _isVi ? 'Thêm ${preset.name}' : 'Add ${preset.name}',
          onPressed: () => _addPreset(preset),
          icon: const AlphaIcon(AlphaIcons.addCircle, size: 20),
        ),
      ),
    );
  }
}

class _ModuleLinkDialog extends StatefulWidget {
  final ModuleLink? editing;
  final bool isVi;
  final ModuleLinkService linkService;

  const _ModuleLinkDialog({
    required this.editing,
    required this.isVi,
    required this.linkService,
  });

  @override
  State<_ModuleLinkDialog> createState() => _ModuleLinkDialogState();
}

class _ModuleLinkDialogState extends State<_ModuleLinkDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _noteCtrl;
  late bool _pinned;
  String? _nameError;
  String? _urlError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.editing?.name ?? '');
    _urlCtrl = TextEditingController(text: widget.editing?.url ?? '');
    _noteCtrl = TextEditingController(text: widget.editing?.note ?? '');
    _pinned = widget.editing?.pinned ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    final nameEmpty = _nameCtrl.text.trim().isEmpty;
    if (nameEmpty) {
      setState(() {
        _nameError = widget.isVi
            ? 'Tên liên kết không được để trống.'
            : 'Link name cannot be empty.';
        _urlError = null;
      });
      return;
    }
    setState(() {
      _saving = true;
      _nameError = null;
      _urlError = null;
    });
    try {
      await widget.linkService.upsertLink(
        id: widget.editing?.id,
        name: _nameCtrl.text,
        url: _urlCtrl.text,
        note: _noteCtrl.text,
        category: widget.editing?.category ?? 'custom',
        iconName: widget.editing?.iconName ?? 'link',
        pinned: _pinned,
        isPreset: widget.editing?.isPreset ?? false,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on FormatException catch (e) {
      if (mounted) setState(() => _urlError = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    return AlertDialog(
      title: Text(
        widget.editing == null
            ? (isVi ? 'Thêm liên kết' : 'Add link')
            : (isVi ? 'Sửa liên kết' : 'Edit link'),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const ValueKey('link-dialog-name'),
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: isVi ? 'Tên' : 'Name',
                  hintText: isVi ? 'VD: Trang dự án' : 'e.g. Project Docs',
                  errorText: _nameError,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('link-dialog-url'),
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: 'URL (http / https)',
                  hintText: 'https://example.com',
                  errorText: _urlError,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('link-dialog-note'),
                controller: _noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: isVi ? 'Ghi chú (tùy chọn)' : 'Note (optional)',
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _pinned,
                title: Text(isVi ? 'Ghim lên đầu' : 'Pin to top'),
                onChanged: (v) => setState(() => _pinned = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(isVi ? 'Hủy' : 'Cancel'),
        ),
        FilledButton(
          key: const ValueKey('link-dialog-save-btn'),
          onPressed: _save,
          child: Text(isVi ? 'Lưu' : 'Save'),
        ),
      ],
    );
  }
}
