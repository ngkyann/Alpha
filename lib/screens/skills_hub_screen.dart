import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../models/ai_skill.dart';
import '../services/skill_discovery_service.dart';
import '../services/skill_service.dart';

/// `SKILL.md` Manager and Skill Auto-Finder.
class SkillsHubScreen extends StatefulWidget {
  const SkillsHubScreen({super.key});

  @override
  State<SkillsHubScreen> createState() => _SkillsHubScreenState();
}

class _SkillsHubScreenState extends State<SkillsHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _skillService = SkillService();
  final _discoveryService = SkillDiscoveryService();

  final _searchController = TextEditingController();
  final _urlController = TextEditingController();

  List<AiSkill> _installed = [];
  List<RemoteSkillCandidate> _searchResults = SkillDiscoveryService.curatedCatalog;

  bool _loading = true;
  bool _searching = false;
  bool _installingUrl = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final skills = await _skillService.loadSkills();
    if (!mounted) return;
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
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _installCandidate(RemoteSkillCandidate candidate) async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    try {
      final raw = await _discoveryService.fetchCandidateMarkdown(candidate);
      final skill = await _skillService.installFromMarkdown(
        raw,
        fallbackSlug: candidate.slug,
        sourceUrl: candidate.rawSkillUrl,
      );
      await _loadAll();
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
      await _loadAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Installed ${skill.name}')),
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
    final controller = TextEditingController(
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

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isVi ? 'Tạo hoặc dán SKILL.md' : 'Create SKILL.md'),
        content: SizedBox(
          width: 560,
          child: TextField(
            controller: controller,
            minLines: 10,
            maxLines: 16,
            decoration: const InputDecoration(
              hintText: 'YAML frontmatter + Markdown',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(isVi ? 'Hủy' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isVi ? 'Lưu skill' : 'Save Skill'),
          ),
        ],
      ),
    );

    if (saved == true && controller.text.trim().isNotEmpty) {
      await _skillService.installFromMarkdown(controller.text);
      await _loadAll();
    }
    controller.dispose();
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
      await _loadAll();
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Skills'),
        actions: [
          IconButton(
            key: const ValueKey('skills-import-btn'),
            tooltip: isVi ? 'Nhập skills (.md / .json)' : 'Import Skills',
            onPressed: _importSkillsFile,
            icon: const Icon(Icons.file_upload_outlined),
          ),
          IconButton(
            key: const ValueKey('skills-export-btn'),
            tooltip: isVi ? 'Xuất tất cả skills (.json)' : 'Export All Skills',
            onPressed: _installed.isEmpty ? null : _exportAllSkills,
            icon: const Icon(Icons.file_download_outlined),
          ),
          IconButton(
            tooltip: isVi ? 'Tạo SKILL.md mới' : 'Create SKILL.md',
            onPressed: _createCustomSkill,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: isVi ? 'Đã cài (${_installed.length})' : 'Installed (${_installed.length})'),
            Tab(text: isVi ? 'Khám phá skills' : 'Find Skills'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 940),
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildInstalledTab(isVi),
                    _buildFindTab(isVi),
                  ],
                ),
              ),
            ),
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
                          Row(
                            children: [
                              Text(
                                _displaySkillTitle(skill, isVi),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(width: 8),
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
                        await _loadAll();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilterChip(
                      label: Text(isVi ? 'Tự kích hoạt' : 'Auto-activate'),
                      selected: skill.autoActivate,
                      onSelected: (v) async {
                        await _skillService.setSkillAutoActivate(skill.slug, v);
                        await _loadAll();
                      },
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: isVi ? 'Xuất .md' : 'Export .md',
                      onPressed: () => _exportSingleSkill(skill),
                      icon: const Icon(Icons.file_download_outlined, size: 18),
                    ),
                    TextButton.icon(
                      onPressed: () => _viewSkillSource(skill),
                      icon: const Icon(Icons.description_outlined, size: 16),
                      label: const Text('SKILL.md'),
                    ),
                    if (!skill.isBuiltIn)
                      IconButton(
                        onPressed: () async {
                          await _skillService.deleteSkill(skill.slug);
                          await _loadAll();
                        },
                        icon: Icon(
                          Icons.delete_outline,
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
                              ? 'VD: spec-kit, memory, flutter...'
                              : 'e.g. spec-kit, memory, flutter...',
                          prefixIcon: const Icon(Icons.search_rounded),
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
                          prefixIcon: const Icon(Icons.link_rounded),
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
                      onPressed: () => _installCandidate(candidate),
                      child: Text(isVi ? 'Tải & cài' : 'Install'),
                    ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
