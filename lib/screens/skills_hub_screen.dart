import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../models/ai_skill.dart';
import '../services/skill_discovery_service.dart';
import '../services/skill_service.dart';
import '../widgets/alpha_icons.dart';
import '../widgets/animated_nav_icons.dart';
import 'module/links_tab.dart';
import 'module/plugins_tab.dart';

/// Unified Module hub (`Skills` / `Plugins` / `Link`).
///
/// Keeps the class name `SkillsHubScreen` for route & shortcut compatibility
/// while surfacing Alpha's 3-tab Module workspace.
class SkillsHubScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onClose;
  final int initialTabIndex;
  final VoidCallback? onAtlUpdated;
  final VoidCallback? onPluginsChanged;
  final VoidCallback? onOpenApiGateway;
  final VoidCallback? onOpenWakeWordSettings;

  const SkillsHubScreen({
    super.key,
    this.embedded = false,
    this.onClose,
    this.initialTabIndex = 0,
    this.onAtlUpdated,
    this.onPluginsChanged,
    this.onOpenApiGateway,
    this.onOpenWakeWordSettings,
  });

  @override
  State<SkillsHubScreen> createState() => _SkillsHubScreenState();
}

class _SkillsHubScreenState extends State<SkillsHubScreen>
    with TickerProviderStateMixin {
  late final TabController _moduleTabController;
  late final TabController _skillsSubTabController;
  final _linksTabKey = GlobalKey<ModuleLinksTabState>();

  final _skillService = SkillService();
  final _discoveryService = SkillDiscoveryService();

  final _searchController = TextEditingController();
  final _urlController = TextEditingController();

  List<AiSkill> _installed = [];
  List<RemoteSkillCandidate> _searchResults = SkillDiscoveryService.curatedCatalog;

  bool _loading = true;
  bool _searching = false;
  bool _installingUrl = false;
  final Set<String> _installingSlugs = {};

  @override
  void initState() {
    super.initState();
    _moduleTabController = TabController(
      length: 3,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
      vsync: this,
    )..addListener(_onModuleTabChanged);
    _skillsSubTabController = TabController(length: 2, vsync: this);
    _loadAll();
  }

  void _onModuleTabChanged() {
    if (!_moduleTabController.indexIsChanging && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _moduleTabController.removeListener(_onModuleTabChanged);
    _moduleTabController.dispose();
    _skillsSubTabController.dispose();
    _searchController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  int _loadAllSeq = 0;

  Future<void> _loadAll({bool showSpinner = true}) async {
    final seq = ++_loadAllSeq;
    if (showSpinner && mounted) setState(() => _loading = true);
    final skills = await _skillService.loadSkills();
    if (!mounted || seq != _loadAllSeq) return;
    setState(() {
      _installed = skills;
      _loading = false;
    });
  }

  Future<void> _searchRemote() async {
    setState(() => _searching = true);
    try {
      final hits = await _discoveryService.searchSkills(_searchController.text);
      if (!mounted) return;
      setState(() => _searchResults = hits);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _installCandidate(RemoteSkillCandidate candidate) async {
    if (!_installingSlugs.add(candidate.slug)) return;
    if (mounted) setState(() {});
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    try {
      final raw = await _discoveryService.fetchCandidateMarkdown(candidate);
      final skill = await _skillService.installFromMarkdown(
        raw,
        fallbackSlug: candidate.slug,
        sourceUrl: candidate.rawSkillUrl,
      );
      await _loadAll(showSpinner: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã cài skill "${skill.name}" (chuẩn SKILL.md)'
                : 'Installed "${skill.name}" (SKILL.md)',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    } finally {
      _installingSlugs.remove(candidate.slug);
      if (mounted) setState(() {});
    }
  }

  Future<void> _installFromUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    setState(() => _installingUrl = true);
    try {
      final raw = await _discoveryService.fetchSkillMarkdownFromUrl(url);
      final skill = await _skillService.installFromMarkdown(raw, sourceUrl: url);
      _urlController.clear();
      await _loadAll(showSpinner: false);
      if (!mounted) return;
      final isVi = Localizations.localeOf(context).languageCode == 'vi';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã cài skill "${skill.name}"'
                : 'Installed ${skill.name}',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    } finally {
      if (mounted) setState(() => _installingUrl = false);
    }
  }

  Future<void> _createCustomSkill() async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => _CreateSkillDialog(isVi: isVi),
    );
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    try {
      await _skillService.installFromMarkdown(raw);
      await _loadAll(showSpinner: false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> _exportAllSkills() async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    try {
      final jsonStr = _skillService.exportAllSkillsJson(_installed);
      final bytes = utf8.encode(jsonStr);
      final saved = await FilePicker.saveFile(
        dialogTitle: isVi ? 'Xuất tất cả skills (.json)' : 'Export All Skills',
        fileName: 'alpha_skills_bundle.json',
        bytes: bytes,
        mimeType: 'application/json',
      );
      if (!mounted) return;
      if (saved != null || kIsWeb) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isVi
                  ? 'Đã xuất ${_installed.length} skill ra JSON!'
                  : 'Exported ${_installed.length} skills to JSON!',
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

  Future<void> _exportSingleSkill(AiSkill skill) async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    try {
      final bytes = utf8.encode(_skillService.exportSkillMarkdown(skill));
      final saved = await FilePicker.saveFile(
        dialogTitle: isVi ? 'Xuất SKILL.md' : 'Export SKILL.md',
        fileName: '${skill.slug}.md',
        bytes: bytes,
        mimeType: 'text/markdown',
      );
      if (!mounted) return;
      if (saved != null || kIsWeb) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isVi
                  ? 'Đã xuất "${skill.name}" (.md)'
                  : 'Exported "${skill.name}" (.md)',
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

  Future<void> _importSkillsFile() async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['md', 'markdown', 'json', 'txt'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return;
      final content = utf8.decode(bytes, allowMalformed: true);
      final imported = await _skillService.importSkillsFromContent(
        content,
        fileName: file.name,
      );
      await _loadAll(showSpinner: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã nhập ${imported.length} skill thành công!'
                : 'Imported ${imported.length} skill(s)!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> _viewSkillSource(AiSkill skill) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${skill.name} (SKILL.md)'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(skill.rawMarkdown),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final tabIdx = _moduleTabController.index;

    return Scaffold(
      key: widget.embedded ? const ValueKey('embedded-module-pane') : null,
      appBar: AppBar(
        leading: widget.embedded && widget.onClose != null
            ? IconButton(
                key: const ValueKey('embedded-module-back-btn'),
                tooltip: isVi ? 'Quay lại trò chuyện' : 'Back to Chat',
                icon: const AlphaIcon(AlphaIcons.back),
                onPressed: widget.onClose,
              )
            : null,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedModuleGlyph(active: true, size: 20),
            SizedBox(width: 8),
            Text('Module'),
          ],
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          if (tabIdx == 0) ...[
            IconButton(
              key: const ValueKey('skills-import-btn'),
              tooltip: isVi ? 'Nhập skills (.md / .json)' : 'Import Skills',
              onPressed: _importSkillsFile,
              icon: const AlphaIcon(AlphaIcons.fileUpload),
            ),
            IconButton(
              key: const ValueKey('skills-export-btn'),
              tooltip: isVi ? 'Xuất tất cả skills (.json)' : 'Export All Skills',
              onPressed: _installed.isEmpty ? null : _exportAllSkills,
              icon: const AlphaIcon(AlphaIcons.fileDownload),
            ),
            IconButton(
              tooltip: isVi ? 'Tạo SKILL.md mới' : 'Create SKILL.md',
              onPressed: _createCustomSkill,
              icon: const AlphaIcon(AlphaIcons.addCircle),
            ),
          ] else if (tabIdx == 2) ...[
            IconButton(
              tooltip: isVi ? 'Thêm liên kết' : 'Add link',
              onPressed: () => _linksTabKey.currentState?.openAddDialog(),
              icon: const AlphaIcon(AlphaIcons.addCircle),
            ),
          ],
        ],
        bottom: TabBar(
          controller: _moduleTabController,
          tabs: [
            Tab(
              key: const ValueKey('module-tab-skills'),
              icon: AnimatedModuleTabIcon(
                kind: ModuleTabKind.skills,
                active: tabIdx == 0,
              ),
              text: 'Skills',
            ),
            Tab(
              key: const ValueKey('module-tab-plugins'),
              icon: AnimatedModuleTabIcon(
                kind: ModuleTabKind.plugins,
                active: tabIdx == 1,
              ),
              text: 'Plugins',
            ),
            Tab(
              key: const ValueKey('module-tab-link'),
              icon: AnimatedModuleTabIcon(
                kind: ModuleTabKind.link,
                active: tabIdx == 2,
              ),
              text: 'Link',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _moduleTabController,
        children: [
          _buildSkillsTab(isVi),
          ModulePluginsTab(
            onAtlUpdated: widget.onAtlUpdated,
            onPluginsChanged: widget.onPluginsChanged,
            onOpenApiGateway: widget.onOpenApiGateway,
            onOpenWakeWordSettings: widget.onOpenWakeWordSettings,
          ),
          ModuleLinksTab(key: _linksTabKey),
        ],
      ),
    );
  }

  Widget _buildSkillsTab(bool isVi) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
            ),
          ),
          child: Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: TabBar(
                controller: _skillsSubTabController,
                isScrollable: false,
                tabs: [
                  Tab(
                    text: isVi
                        ? 'Đã cài (${_installed.length})'
                        : 'Installed (${_installed.length})',
                  ),
                  Tab(text: isVi ? 'Khám phá skills' : 'Find Skills'),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: TabBarView(
                controller: _skillsSubTabController,
                children: [
                  _buildInstalledTab(isVi),
                  _buildFindTab(isVi),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _displaySkillTitle(AiSkill skill, bool isVi) {
    return switch (skill.slug) {
      'graphiti-context' => isVi ? 'Đồ thị ngữ cảnh' : 'Context Graph',
      _ => skill.name,
    };
  }

  String _displaySkillCommand(AiSkill skill) {
    return skill.slug == 'graphiti-context'
        ? '/context-graph'
        : '/${skill.slug}';
  }

  String _localizedSkillDescription(AiSkill skill, bool isVi) {
    if (!isVi) return skill.description;
    return switch (skill.slug) {
      'ai-memory' =>
        'Trích xuất và tự động gợi nhớ ngữ cảnh xuyên suốt các phiên trò chuyện.',
      'find-skills' =>
        'Tìm kiếm, đánh giá và cài đặt các quy trình theo chuẩn SKILL.md.',
      'graphiti-context' =>
        'Đồ thị liên kết thực thể để theo dõi dự án, công cụ và các phụ thuộc.',
      'spec-kit' =>
        'Quy trình làm việc có cấu trúc (Đặc tả -> Kế hoạch -> Triển khai -> Kiểm thử).',
      _ => skill.description,
    };
  }

  Widget _buildInstalledTab(bool isVi) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _installed.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final skill = _installed[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                _displaySkillTitle(skill, isVi),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              Chip(
                                label: Text(
                                  _displaySkillCommand(skill),
                                  style: const TextStyle(fontSize: 11),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _localizedSkillDescription(skill, isVi),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: skill.enabled,
                      onChanged: (v) async {
                        await _skillService.setSkillEnabled(skill.slug, v);
                        await _loadAll(showSpinner: false);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      label: Text(isVi ? 'Tự kích hoạt' : 'Auto-activate'),
                      selected: skill.autoActivate,
                      onSelected: (v) async {
                        await _skillService.setSkillAutoActivate(skill.slug, v);
                        await _loadAll(showSpinner: false);
                      },
                    ),
                    IconButton(
                      tooltip: isVi ? 'Xuất .md' : 'Export .md',
                      onPressed: () => _exportSingleSkill(skill),
                      icon: const AlphaIcon(AlphaIcons.fileDownload, size: 18),
                    ),
                    TextButton.icon(
                      onPressed: () => _viewSkillSource(skill),
                      icon: const AlphaIcon(AlphaIcons.fileText, size: 16),
                      label: const Text('SKILL.md'),
                    ),
                    if (!skill.isBuiltIn)
                      IconButton(
                        onPressed: () async {
                          await _skillService.deleteSkill(skill.slug);
                          await _loadAll(showSpinner: false);
                        },
                        icon: AlphaIcon(
                          AlphaIcons.delete,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFindTab(bool isVi) {
    final installedSlugs = _installed.map((s) => s.slug).toSet();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isVi
                      ? 'Tìm & cài đặt skills từ GitHub hoặc thư mục mẫu'
                      : 'Search & Install Skills from GitHub or Catalog',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onSubmitted: (_) => _searchRemote(),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: isVi
                              ? 'spec-kit, memory, flutter...'
                              : 'spec-kit, memory, flutter...',
                          prefixIcon: const AlphaIcon(AlphaIcons.search),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _searching ? null : _searchRemote,
                      child: _searching
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(isVi ? 'Tìm' : 'Search'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _urlController,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: isVi
                              ? 'Hoặc dán link GitHub repo / raw SKILL.md...'
                              : 'Or paste a GitHub repo / raw SKILL.md URL...',
                          prefixIcon: const AlphaIcon(AlphaIcons.link),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _installingUrl ? null : _installFromUrl,
                      child: _installingUrl
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(isVi ? 'Tải từ URL' : 'Install URL'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final candidate in _searchResults) ...[
          Card(
            child: ListTile(
              title: Text(
                candidate.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(candidate.description),
                  const SizedBox(height: 3),
                  Text(
                    candidate.stars != null
                        ? '${candidate.sourceLabel} • ★ ${candidate.stars}'
                        : candidate.sourceLabel,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              trailing: installedSlugs.contains(candidate.slug)
                  ? Chip(label: Text(isVi ? 'Đã cài' : 'Installed'))
                  : FilledButton.tonal(
                      onPressed: _installingSlugs.contains(candidate.slug)
                          ? null
                          : () => _installCandidate(candidate),
                      child: _installingSlugs.contains(candidate.slug)
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(isVi ? 'Tải & cài' : 'Install'),
                    ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _CreateSkillDialog extends StatefulWidget {
  final bool isVi;
  const _CreateSkillDialog({required this.isVi});

  @override
  State<_CreateSkillDialog> createState() => _CreateSkillDialogState();
}

class _CreateSkillDialogState extends State<_CreateSkillDialog> {
  final _controller = TextEditingController(
    text: '''---
name: my-custom-skill
description: Describe when Alpha should activate this skill.
triggers: ["my-trigger", "keyword"]
tags: ["custom"]
---
# Instructions
1. Follow these steps whenever triggered.
''',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isVi ? 'Tạo hoặc dán SKILL.md' : 'Create SKILL.md'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 560,
          child: TextField(
            controller: _controller,
            minLines: 10,
            maxLines: 16,
            decoration: const InputDecoration(
              hintText: 'YAML frontmatter + Markdown',
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.isVi ? 'Hủy' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.isVi ? 'Lưu skill' : 'Save Skill'),
        ),
      ],
    );
  }
}
