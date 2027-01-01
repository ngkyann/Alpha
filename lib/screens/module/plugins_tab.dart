import 'package:flutter/material.dart';

import '../../core/app_version.dart';
import '../../models/internal_plugin.dart';
import '../../services/atl_service.dart';
import '../../services/internal_plugin_service.dart';
import '../../services/settings_service.dart';
import '../../services/wake_word_service.dart';
import '../../widgets/alpha_icons.dart';
import '../../widgets/alpha_motion.dart';
import '../api_bridge_screen.dart';
import '../chat/prompt_service.dart';
import '../settings_screen.dart';

/// Module → Plugins tab managing Alpha's internal orchestrator plugins (`v2.0.0`).
class ModulePluginsTab extends StatefulWidget {
  final VoidCallback? onAtlUpdated;
  final VoidCallback? onPluginsChanged;
  final VoidCallback? onOpenApiGateway;
  final VoidCallback? onOpenWakeWordSettings;
  final InternalPluginService? pluginService;
  final AtlService? atlService;
  final SettingsService? settingsService;

  const ModulePluginsTab({
    super.key,
    this.onAtlUpdated,
    this.onPluginsChanged,
    this.onOpenApiGateway,
    this.onOpenWakeWordSettings,
    this.pluginService,
    this.atlService,
    this.settingsService,
  });

  @override
  State<ModulePluginsTab> createState() => _ModulePluginsTabState();
}

class _ModulePluginsTabState extends State<ModulePluginsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final InternalPluginService _pluginService;
  late final AtlService _atlService;
  late final bool _ownsAtl;
  late final SettingsService _settings;
  final _searchController = TextEditingController();

  Map<String, bool> _enabledStates = {};
  String? _atlVersion;
  bool _atlAutoUpdate = true;
  bool _updatingAtl = false;
  List<AtlTagDetail> _atlTagDetails = const [];
  bool _wakeWordEnabled = false;
  String _wakeWordPhrase = 'Hey Alpha';
  bool _loading = true;

  bool get _isVi => Localizations.localeOf(context).languageCode == 'vi';

  @override
  void initState() {
    super.initState();
    _pluginService = widget.pluginService ?? InternalPluginService();
    _ownsAtl = widget.atlService == null;
    _atlService = widget.atlService ?? AtlService();
    _settings = widget.settingsService ?? SettingsService();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_ownsAtl) _atlService.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final states = await _pluginService.loadEnabledStates();
    final atlLocal = await _atlService.getLocalAtl();
    final autoUpdate = await _settings.getAtlAutoUpdateEnabled();
    final wakeEnabled = await _settings.getWakeWordEnabled();
    final wakePhrase = await _settings.getWakeWordPhrase();
    final details = await PromptService(
      atlService: _atlService,
      pluginService: _pluginService,
    ).listTagDetails();

    if (!mounted) return;
    setState(() {
      _enabledStates = states;
      _atlVersion = atlLocal['version'];
      _atlAutoUpdate = autoUpdate;
      _atlTagDetails = details;
      _wakeWordEnabled = wakeEnabled;
      _wakeWordPhrase = wakePhrase;
      _loading = false;
    });
  }

  int _tagLoadSeq = 0;

  // ignore: avoid_positional_boolean_parameters
  Future<void> _togglePlugin(InternalPluginDefinition def, bool value) async {
    if (def.id == InternalPluginService.wakeWordId) {
      if (value) {
        final perm = await WakeWordService.requestMicPermission();
        if (perm == MicPermissionResult.denied ||
            perm == MicPermissionResult.permanentlyDenied) {
          if (perm == MicPermissionResult.permanentlyDenied) {
            await WakeWordService.openMicPermissionSettings();
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _isVi
                      ? 'Cần cấp quyền micro.'
                      : 'Grant mic permission.',
                ),
              ),
            );
          }
          return;
        }
      }
      await _settings.saveWakeWordEnabled(value);
      await _pluginService.setEnabled(def.id, value);
      if (!mounted) return;
      setState(() {
        _wakeWordEnabled = value;
        _enabledStates[def.id] = value;
      });
      widget.onPluginsChanged?.call();
      return;
    }

    await _pluginService.setEnabled(def.id, value);
    if (!mounted) return;
    setState(() => _enabledStates[def.id] = value);
    if (def.id == InternalPluginService.atlId) {
      final seq = ++_tagLoadSeq;
      final details = await PromptService(
        atlService: _atlService,
        pluginService: _pluginService,
      ).listTagDetails();
      if (mounted && seq == _tagLoadSeq) {
        setState(() => _atlTagDetails = details);
      }
      widget.onAtlUpdated?.call();
    }
    widget.onPluginsChanged?.call();
  }

  Future<void> _updateAtlNow() async {
    if (_updatingAtl) return;
    setState(() => _updatingAtl = true);
    String? lastStatus;
    try {
      final updated = await _atlService.checkAndDownload(
        onStatus: (msg) => lastStatus = msg,
      );
      await _load();
      if (updated) {
        widget.onAtlUpdated?.call();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updated
                ? (_isVi ? 'Đã cập nhật ATL mới nhất.' : 'ATL updated successfully.')
                : (lastStatus ??
                      (_isVi
                          ? 'ATL đã ở phiên bản mới nhất.'
                          : 'ATL is already up to date.')),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isVi ? 'Cập nhật ATL thất bại: $e' : 'ATL update failed: $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingAtl = false);
    }
  }

  Future<void> _showAllAtlTagsDialog({String? highlightTag}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _AtlTagsInspectorDialog(
        details: _atlTagDetails,
        version: _atlVersion,
        isVi: _isVi,
        highlightTag: highlightTag,
      ),
    );
  }

  void _openApiGateway() {
    if (widget.onOpenApiGateway != null) {
      widget.onOpenApiGateway!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ApiBridgeScreen()),
    );
  }

  Future<void> _openWakeWordSettings() async {
    if (widget.onOpenWakeWordSettings != null) {
      widget.onOpenWakeWordSettings!();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SettingsScreen(initialCategoryIndex: 5),
      ),
    );
    if (mounted) await _load();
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
    final filtered = InternalPluginService.registry.where((def) {
      if (query.isEmpty) return true;
      return def.title(isVi: _isVi).toLowerCase().contains(query) ||
          def.description(isVi: _isVi).toLowerCase().contains(query) ||
          def.id.toLowerCase().contains(query);
    }).toList(growable: false);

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
                    key: const ValueKey('module-plugins-search'),
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: _isVi
                          ? 'Tìm plugin nội bộ...'
                          : 'Search internal plugins...',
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Text(
                    _isVi
                        ? 'Nội bộ • v${AppVersion.version}'
                        : 'Internal • v${AppVersion.version}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: Text(
                    _isVi
                        ? 'Không tìm thấy plugin phù hợp.'
                        : 'No matching plugins found.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (var i = 0; i < filtered.length; i++) ...[
                AlphaReveal(
                  duration: i < 5
                      ? AlphaMotion.normal + Duration(milliseconds: i * 25)
                      : AlphaMotion.fast,
                  child: _buildPluginCard(context, filtered[i]),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildPluginCard(
    BuildContext context,
    InternalPluginDefinition def,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isEnabled = def.id == InternalPluginService.wakeWordId
        ? _wakeWordEnabled
        : (_enabledStates[def.id] ?? def.defaultEnabled);

    return Card(
      key: ValueKey('plugin-card-${def.id}'),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isEnabled
                        ? colors.primaryContainer
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: AlphaIcon(
                      def.icon,
                      size: 20,
                      color: isEnabled
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            def.title(isVi: _isVi),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (def.id == InternalPluginService.wakeWordId)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _wakeWordPhrase,
                                style: theme.textTheme.labelSmall,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        def.description(isVi: _isVi),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.38,
                        ),
                      ),
                    ],
                  ),
                ),
                if (def.supportsToggle)
                  Switch(
                    key: ValueKey('plugin-switch-${def.id}'),
                    value: isEnabled,
                    onChanged: (v) => _togglePlugin(def, v),
                  )
                else if (def.id == InternalPluginService.localApiGatewayId)
                  FilledButton.tonal(
                    key: const ValueKey('plugin-open-gateway-btn'),
                    onPressed: _openApiGateway,
                    child: Text(_isVi ? 'Mở' : 'Open'),
                  ),
              ],
            ),
            if (def.id == InternalPluginService.atlId) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      _isVi
                          ? 'Phiên bản: ${_atlVersion ?? "chưa tải"}'
                          : 'Version: ${_atlVersion ?? "not loaded"}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                  FilledButton.tonalIcon(
                    key: const ValueKey('plugin-atl-update-btn'),
                    onPressed: _updatingAtl ? null : _updateAtlNow,
                    icon: _updatingAtl
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const AlphaIcon(AlphaIcons.download, size: 16),
                    label: Text(_isVi ? 'Cập nhật ATL' : 'Update ATL'),
                  ),
                  FilterChip(
                    key: const ValueKey('plugin-atl-autoupdate-chip'),
                    label: Text(
                      _isVi ? 'Tự động cập nhật' : 'Auto-update',
                    ),
                    selected: _atlAutoUpdate,
                    onSelected: (v) async {
                      await _settings.saveAtlAutoUpdateEnabled(v);
                      if (mounted) setState(() => _atlAutoUpdate = v);
                    },
                  ),
                ],
              ),
              if (_atlTagDetails.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final detail in _atlTagDetails.take(10))
                      ActionChip(
                        key: ValueKey('plugin-atl-tag-${detail.tag}'),
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        label: Text(
                          detail.tag,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                          ),
                        ),
                        onPressed: () =>
                            _showAllAtlTagsDialog(highlightTag: detail.tag),
                      ),
                    ActionChip(
                      key: const ValueKey('plugin-atl-tags-btn'),
                      visualDensity: VisualDensity.compact,
                      avatar: const AlphaIcon(AlphaIcons.expand, size: 13),
                      label: Text(
                        _atlTagDetails.length > 10
                            ? '+${_atlTagDetails.length - 10} • ${_isVi ? "Xem tất cả" : "View all"}'
                            : (_isVi ? 'Xem chi tiết' : 'View details'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _showAllAtlTagsDialog(),
                    ),
                  ],
                ),
              ],
            ],
            if (def.id == InternalPluginService.wakeWordId) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('plugin-open-wakeword-settings-btn'),
                  onPressed: _openWakeWordSettings,
                  icon: const AlphaIcon(AlphaIcons.settings, size: 16),
                  label: Text(
                    _isVi ? 'Cấu hình bong bóng & khẩu lệnh' : 'Configure bubble & phrase',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AtlTagsInspectorDialog extends StatefulWidget {
  final List<AtlTagDetail> details;
  final String? version;
  final bool isVi;
  final String? highlightTag;

  const _AtlTagsInspectorDialog({
    required this.details,
    required this.version,
    required this.isVi,
    this.highlightTag,
  });

  @override
  State<_AtlTagsInspectorDialog> createState() =>
      _AtlTagsInspectorDialogState();
}

class _AtlTagsInspectorDialogState extends State<_AtlTagsInspectorDialog> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = widget.details.where((d) {
      if (query.isEmpty) return true;
      return d.tag.toLowerCase().contains(query) ||
          d.description.toLowerCase().contains(query);
    }).toList(growable: false);

    return AlertDialog(
      key: const ValueKey('atl-tags-inspector-dialog'),
      title: Text(
        widget.isVi
            ? 'Chi tiết thẻ ATL (${widget.details.length})'
            : 'ATL Tags (${widget.details.length})',
      ),
      content: SizedBox(
        width: 520,
        height: 400,
        child: Column(
          children: [
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                hintText: widget.isVi
                    ? 'Tìm thẻ hoặc công dụng...'
                    : 'Search tags or purpose...',
                prefixIcon: const AlphaIcon(AlphaIcons.search, size: 18),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (_, index) {
                  final item = filtered[index];
                  final highlighted = item.tag == widget.highlightTag;
                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: highlighted
                          ? colors.primaryContainer.withValues(alpha: 0.65)
                          : colors.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: highlighted
                          ? Border.all(color: colors.primary)
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.tag,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            height: 1.38,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.isVi ? 'Đóng' : 'Close'),
        ),
      ],
    );
  }
}
