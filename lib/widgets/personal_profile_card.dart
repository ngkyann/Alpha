import 'package:flutter/material.dart';

import '../models/personal_profile.dart';
import '../services/personal_profile_service.dart';
import '../services/settings_service.dart';
import 'alpha_icons.dart';

/// Privacy-first `Personal Intelligence` & editable `Memory Summary` card
/// embedded inside `Settings → AI & Memory`.
///
/// - Toggle 1: Real-time personalized lobby greeting (local schedule only).
/// - Toggle 2: Opt-in switch allowing `Memory Summary` to affect chat replies
///   (default **OFF**).
/// - Structured sections: Core, Coding & Projects, Habits & Schedule with
///   inline add/edit/delete and manual refresh (Temporary 24h chats excluded).
class PersonalProfileCard extends StatefulWidget {
  final VoidCallback? onSettingsChanged;

  const PersonalProfileCard({super.key, this.onSettingsChanged});

  @override
  State<PersonalProfileCard> createState() => _PersonalProfileCardState();
}

class _PersonalProfileCardState extends State<PersonalProfileCard> {
  final _profileService = PersonalProfileService();
  final _settings = SettingsService();

  PersonalProfileSnapshot _snapshot = const PersonalProfileSnapshot();
  bool _greetingEnabled = true;
  bool _useInChat = false;
  bool _refreshing = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await Future.wait([
      _profileService.load(),
      _settings.getPersonalGreetingEnabled(),
      _settings.getUsePersonalProfileInChat(),
    ]);
    if (!mounted) return;
    setState(() {
      _snapshot = values[0] as PersonalProfileSnapshot;
      _greetingEnabled = values[1] as bool;
      _useInChat = values[2] as bool;
      _loaded = true;
    });
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      final updated = await _profileService.refreshFromConversations();
      if (!mounted) return;
      setState(() => _snapshot = updated);
      widget.onSettingsChanged?.call();
    } catch (_) {
      // Gracefully keep existing snapshot if SQLite is uninitialized in tests.
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _openEditor({PersonalProfileItem? existing}) async {
    final result = await showDialog<_ProfileDraft>(
      context: context,
      builder: (_) => _ProfileItemDialog(existing: existing),
    );
    if (result == null || !mounted) return;
    final next = existing == null
        ? await _profileService.addItem(
            category: result.category,
            text: result.text,
          )
        : await _profileService.updateItem(
            id: existing.id,
            category: result.category,
            text: result.text,
          );
    if (!mounted) return;
    setState(() => _snapshot = next);
    widget.onSettingsChanged?.call();
  }

  Future<void> _deleteItem(String id) async {
    final next = await _profileService.deleteItem(id);
    if (!mounted) return;
    setState(() => _snapshot = next);
    widget.onSettingsChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      key: const ValueKey('personal-profile-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AlphaIcon(
                      AlphaIcons.sparkles,
                      size: 19,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isVi
                            ? 'Hồ sơ cá nhân (Memory Summary)'
                            : 'Personal Profile (Memory Summary)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      key: const ValueKey('personal-profile-refresh-btn'),
                      onPressed: _refreshing ? null : _refresh,
                      icon: _refreshing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const AlphaIcon(AlphaIcons.refresh, size: 16),
                      label: Text(isVi ? 'Cập nhật' : 'Refresh'),
                    ),
                    IconButton(
                      key: const ValueKey('personal-profile-add-btn'),
                      tooltip: isVi ? 'Thêm mục' : 'Add item',
                      onPressed: () => _openEditor(),
                      icon: const AlphaIcon(AlphaIcons.add, size: 18),
                    ),
                  ],
                ),
              ],
            ),
            Text(
              isVi
                  ? 'Trích xuất 100% cục bộ từ cuộc trò chuyện thường. Tuyệt đối loại trừ Cuộc trò chuyện tạm thời 24h.'
                  : 'Extracted 100% locally from normal chats. 24h Temporary Chats are strictly excluded.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const ValueKey('personal-greeting-switch'),
              contentPadding: EdgeInsets.zero,
              value: _greetingEnabled,
              title: Text(
                isVi
                    ? 'Lời chào cá nhân hóa theo thời gian thực'
                    : 'Real-time personalized greeting',
              ),
              subtitle: Text(
                isVi
                    ? 'Tự đổi câu chào ở sảnh trống theo buổi, cuối tuần và thói quen giờ mở app.'
                    : 'Adapts lobby greetings to time of day, weekends, and local open-hour habits.',
                style: theme.textTheme.bodySmall,
              ),
              onChanged: (value) async {
                await _settings.savePersonalGreetingEnabled(value);
                if (!mounted) return;
                setState(() => _greetingEnabled = value);
                widget.onSettingsChanged?.call();
              },
            ),
            SwitchListTile(
              key: const ValueKey('use-personal-profile-switch'),
              contentPadding: EdgeInsets.zero,
              value: _useInChat,
              title: Text(
                isVi
                    ? 'Tham chiếu dữ liệu cá nhân trong hội thoại'
                    : 'Use personal profile in chat',
              ),
              subtitle: Text(
                isVi
                    ? 'Mặc định tắt. Chỉ khi bật, AI mới được phép đọc Memory Summary bên dưới khi trả lời.'
                    : 'Off by default. Only when enabled can AI read your Memory Summary below.',
                style: theme.textTheme.bodySmall,
              ),
              onChanged: (value) async {
                await _settings.saveUsePersonalProfileInChat(value);
                if (!mounted) return;
                setState(() => _useInChat = value);
                widget.onSettingsChanged?.call();
              },
            ),
            const Divider(height: 20),
            if (!_loaded)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_snapshot.items.isEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isVi
                      ? 'Chưa có mục hồ sơ nào. Nhấn "Cập nhật" để trích xuất cục bộ hoặc dấu + để tự thêm.'
                      : 'No profile items yet. Tap Refresh to summarize locally or + to add manually.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else
              for (final cat in PersonalProfileCategory.values)
                _buildCategoryGroup(theme, colors, cat, isVi),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryGroup(
    ThemeData theme,
    ColorScheme colors,
    PersonalProfileCategory category,
    bool isVi,
  ) {
    final group = _snapshot.items
        .where((item) => item.category == category)
        .toList(growable: false);
    if (group.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.label(isVi: isVi),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 6),
          for (final item in group)
            Container(
              key: ValueKey('profile-item-${item.id}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(item.text, style: theme.textTheme.bodyMedium),
                  ),
                  IconButton(
                    key: ValueKey('profile-edit-${item.id}'),
                    visualDensity: VisualDensity.compact,
                    tooltip: isVi ? 'Chỉnh sửa' : 'Edit',
                    onPressed: () => _openEditor(existing: item),
                    icon: const AlphaIcon(AlphaIcons.edit, size: 16),
                  ),
                  IconButton(
                    key: ValueKey('profile-delete-${item.id}'),
                    visualDensity: VisualDensity.compact,
                    tooltip: isVi ? 'Xóa' : 'Delete',
                    onPressed: () => _deleteItem(item.id),
                    icon: AlphaIcon(
                      AlphaIcons.delete,
                      size: 16,
                      color: colors.error,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileDraft {
  final PersonalProfileCategory category;
  final String text;
  const _ProfileDraft(this.category, this.text);
}

class _ProfileItemDialog extends StatefulWidget {
  final PersonalProfileItem? existing;
  const _ProfileItemDialog({this.existing});

  @override
  State<_ProfileItemDialog> createState() => _ProfileItemDialogState();
}

class _ProfileItemDialogState extends State<_ProfileItemDialog> {
  late final TextEditingController _textController;
  late PersonalProfileCategory _category;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.existing?.text ?? '');
    _category = widget.existing?.category ?? PersonalProfileCategory.core;
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? (isVi ? 'Thêm mục hồ sơ' : 'Add profile item')
            : (isVi ? 'Chỉnh sửa mục hồ sơ' : 'Edit profile item'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<PersonalProfileCategory>(
            initialValue: _category,
            decoration: InputDecoration(
              isDense: true,
              labelText: isVi ? 'Nhóm' : 'Section',
            ),
            items: [
              for (final cat in PersonalProfileCategory.values)
                DropdownMenuItem(
                  value: cat,
                  child: Text(cat.label(isVi: isVi)),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('profile-dialog-text-field'),
            controller: _textController,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(
              isDense: true,
              labelText: isVi ? 'Nội dung' : 'Summary note',
            ),
          ),
        ],
      ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isVi ? 'Hủy' : 'Cancel'),
        ),
        FilledButton(
          key: const ValueKey('profile-dialog-save-btn'),
          onPressed: () {
            final clean = _textController.text.trim();
            if (clean.isEmpty) return;
            Navigator.pop(context, _ProfileDraft(_category, clean));
          },
          child: Text(isVi ? 'Lưu' : 'Save'),
        ),
      ],
    );
  }
}
