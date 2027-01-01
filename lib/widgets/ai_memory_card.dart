import 'package:flutter/material.dart';

import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/memory_item.dart';
import '../services/memory_service.dart';
import 'alpha_icons.dart';

/// Compact card managing persistent AI memories and entity relation chips.
/// Hosted inside `Storage → Chats` alongside [PersonalProfileCard].
class AiMemoryCard extends StatefulWidget {
  final MemoryService? memoryService;
  final VoidCallback? onChanged;

  const AiMemoryCard({
    super.key,
    this.memoryService,
    this.onChanged,
  });

  @override
  State<AiMemoryCard> createState() => _AiMemoryCardState();
}

class _AiMemoryCardState extends State<AiMemoryCard> {
  late final MemoryService _memoryService;
  final TextEditingController _controller = TextEditingController();
  List<MemoryItem> _memories = const [];
  List<MemoryRelation> _relations = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _memoryService = widget.memoryService ?? MemoryService();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final memories = await _memoryService.loadMemories();
      final relations = await _memoryService.loadRelations();
      if (!mounted) return;
      setState(() {
        _memories = memories;
        _relations = relations;
      });
    } catch (_) {
      // Graceful empty state if SQLite is unavailable in isolated tests.
    }
  }

  Future<void> _add() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await _memoryService.saveMemory(content: text, category: 'manual');
      _controller.clear();
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColors = theme.extension<AppStatusColors>();

    return Card(
      key: const ValueKey('ai-memory-card'),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AlphaIcon(
                  AlphaIcons.reasoning,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isVi
                        ? 'Trí nhớ AI (${_memories.length})'
                        : 'AI Memory (${_memories.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_relations.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: (statusColors?.info ?? colors.primary)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_relations.length}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColors?.info ?? colors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('ai-memory-input'),
                    controller: _controller,
                    onSubmitted: (_) => _add(),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: isVi
                          ? 'Ghi nhớ cho AI...'
                          : 'Add memory...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('ai-memory-save-btn'),
                  onPressed: _busy ? null : _add,
                  child: Text(isVi ? 'Lưu' : 'Save'),
                ),
              ],
            ),
            if (_relations.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _relations
                    .map(
                      (r) => InputChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          r.displayTriple,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onDeleted: () async {
                          await _memoryService.deleteRelation(r.id);
                          await _load();
                          widget.onChanged?.call();
                        },
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
            const SizedBox(height: 10),
            if (_memories.isEmpty)
              Text(
                isVi ? 'Chưa có trí nhớ.' : 'No memories yet.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              )
            else
              for (var i = 0; i < _memories.length; i++) ...[
                Container(
                  margin: EdgeInsets.only(
                    bottom: i < _memories.length - 1 ? 6 : 0,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _memories[i].content,
                              style: theme.textTheme.bodyMedium,
                            ),
                            Text(
                              _memories[i].category,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.delete,
                        visualDensity: VisualDensity.compact,
                        icon: AlphaIcon(
                          AlphaIcons.delete,
                          size: 18,
                          color: colors.error,
                        ),
                        onPressed: () async {
                          await _memoryService.deleteMemory(_memories[i].id);
                          await _load();
                          widget.onChanged?.call();
                        },
                      ),
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}
