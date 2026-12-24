import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/conversation.dart';

typedef RenameConversationCallback = void Function(String id, String title);

class ConversationSidebar extends StatefulWidget {
  final List<Conversation> conversations;
  final String? selectedConversationId;

  final VoidCallback onNewChat;
  final ValueChanged<Conversation> onSelect;
  final RenameConversationCallback onRename;
  final ValueChanged<Conversation> onArchive;
  final ValueChanged<Conversation> onPin;
  final ValueChanged<Conversation> onDelete;
  final VoidCallback? onClose;
  final VoidCallback? onOpenSkills;
  final VoidCallback? onOpenSettings;
  final ValueChanged<Conversation>? onExportConversation;
  final bool isDrawer;
  final DateTime? nowOverride;

  const ConversationSidebar({
    super.key,
    required this.conversations,
    required this.selectedConversationId,
    required this.onNewChat,
    required this.onSelect,
    required this.onRename,
    required this.onArchive,
    required this.onPin,
    required this.onDelete,
    this.onClose,
    this.onOpenSkills,
    this.onOpenSettings,
    this.onExportConversation,
    this.isDrawer = true,
    this.nowOverride,
  });

  @override
  State<ConversationSidebar> createState() => _ConversationSidebarState();
}

enum _SidebarTab { recent, archived, temporary }

class _ConversationSidebarState extends State<ConversationSidebar> {
  final TextEditingController _searchController = TextEditingController();

  _SidebarTab _activeTab = _SidebarTab.recent;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DateTime get _now => widget.nowOverride ?? DateTime.now();

  List<Conversation> get _filteredConversations {
    return widget.conversations.where((conversation) {
      switch (_activeTab) {
        case _SidebarTab.recent:
          if (conversation.isArchived) return false;
        case _SidebarTab.archived:
          if (!conversation.isArchived) return false;
        case _SidebarTab.temporary:
          if (!conversation.isTemporary || conversation.isArchived) return false;
      }

      if (_query.trim().isEmpty) return true;

      return conversation.title.toLowerCase().contains(
        _query.trim().toLowerCase(),
      );
    }).toList();
  }

  Future<void> _renameConversation(Conversation conversation) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: conversation.title);

    final newTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.renameConversation),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 80,
            decoration: InputDecoration(
              hintText: l10n.conversationName,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (value) {
              Navigator.pop(dialogContext, value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, controller.text);
              },
              child: Text(l10n.save),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (newTitle == null || newTitle.trim().isEmpty) {
      return;
    }

    widget.onRename(conversation.id, newTitle.trim());
  }

  Future<void> _confirmDelete(Conversation conversation) async {
    final l10n = AppLocalizations.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteConversationTitle),
        content: Text(l10n.deleteConversationContent),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      widget.onDelete(conversation);
    }
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _conversationTile(Conversation conversation) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final selected = conversation.id == widget.selectedConversationId;
    final colorScheme = Theme.of(context).colorScheme;
    final now = _now;
    final isTemp = conversation.isTemporary;
    final expiringSoon = isTemp && conversation.isExpiringSoonAt(now);
    const warningAmber = Color(0xFFD97706);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Material(
        color: selected ? colorScheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => widget.onSelect(conversation),
          child: Padding(
            padding: const EdgeInsets.only(
              left: 12,
              right: 4,
              top: 5,
              bottom: 5,
            ),
            child: Row(
              children: [
                Icon(
                  isTemp
                      ? (expiringSoon
                            ? Icons.hourglass_bottom_rounded
                            : Icons.hourglass_top_rounded)
                      : conversation.isPinned
                      ? Icons.push_pin_outlined
                      : conversation.isBranch
                      ? Icons.call_split_rounded
                      : Icons.chat_bubble_outline,
                  size: 17,
                  color: expiringSoon
                      ? warningAmber
                      : isTemp
                      ? colorScheme.primary
                      : conversation.isBranch
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    conversation.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (isTemp)
                  Container(
                    key: ValueKey('temp-badge-${conversation.id}'),
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: expiringSoon
                          ? warningAmber.withValues(alpha: 0.16)
                          : colorScheme.primaryContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      conversation.formatRemainingTimeAt(now, isVi: isVi),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: expiringSoon
                            ? warningAmber
                            : colorScheme.primary,
                      ),
                    ),
                  ),
                PopupMenuButton<String>(
                  tooltip: l10n.options,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 8,
                  icon: const Icon(Icons.more_horiz, size: 20),
                  onSelected: (action) {
                    switch (action) {
                      case 'rename':
                        _renameConversation(conversation);
                      case 'pin':
                        widget.onPin(conversation);
                      case 'archive':
                        widget.onArchive(conversation);
                      case 'export':
                        widget.onExportConversation?.call(conversation);
                      case 'delete':
                        _confirmDelete(conversation);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'rename',
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.edit_outlined),
                        title: Text(l10n.rename),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'pin',
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          conversation.isPinned
                              ? Icons.push_pin
                              : Icons.push_pin_outlined,
                        ),
                        title: Text(
                          conversation.isPinned ? l10n.unpin : l10n.pin,
                        ),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'archive',
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          conversation.isArchived
                              ? Icons.unarchive_outlined
                              : Icons.archive_outlined,
                        ),
                        title: Text(
                          conversation.isArchived
                              ? l10n.unarchive
                              : l10n.archive,
                        ),
                      ),
                    ),
                    if (widget.onExportConversation != null)
                      PopupMenuItem(
                        value: 'export',
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.file_download_outlined),
                          title: Text(
                            Localizations.localeOf(context).languageCode == 'vi'
                                ? 'Xuất JSON'
                                : 'Export JSON',
                          ),
                        ),
                      ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.delete),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final conversations = _filteredConversations;
    final pinned = conversations.where((item) => item.isPinned).toList();
    final unpinned = conversations.where((item) => !item.isPinned).toList();

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(const Duration(days: 7));

    final todayItems = <Conversation>[];
    final weekItems = <Conversation>[];
    final olderItems = <Conversation>[];

    for (final conv in unpinned) {
      final dt = conv.updatedDate;
      if (!dt.isBefore(todayStart)) {
        todayItems.add(conv);
      } else if (!dt.isBefore(weekStart)) {
        weekItems.add(conv);
      } else {
        olderItems.add(conv);
      }
    }

    final colorScheme = Theme.of(context).colorScheme;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    return Material(
      color: colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: widget.isDrawer
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            )
          : const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Alpha',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.closeSidebar,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.view_sidebar_outlined, size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: FilledButton.icon(
                onPressed: widget.onNewChat,
                icon: const Icon(Icons.edit_square, size: 18),
                label: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.newConversation,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  alignment: Alignment.centerLeft,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _query = value);
                },
                decoration: InputDecoration(
                  hintText: l10n.searchConversations,
                  prefixIcon: const Icon(Icons.search, size: 19),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close, size: 18),
                        ),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: SegmentedButton<_SidebarTab>(
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  padding: WidgetStateProperty.all(
                    const EdgeInsets.symmetric(horizontal: 6),
                  ),
                ),
                segments: [
                  ButtonSegment(
                    value: _SidebarTab.recent,
                    label: Text(
                      l10n.recent,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  ButtonSegment(
                    value: _SidebarTab.archived,
                    label: Text(
                      l10n.saved,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  ButtonSegment(
                    value: _SidebarTab.temporary,
                    label: Text(
                      isVi ? 'Tạm thời' : 'Temp',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
                selected: {_activeTab},
                onSelectionChanged: (selection) {
                  setState(() {
                    _activeTab = selection.first;
                  });
                },
                showSelectedIcon: false,
              ),
            ),
            Expanded(
              child: conversations.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          _query.isNotEmpty
                              ? l10n.noConversationSearchResult
                              : _activeTab == _SidebarTab.archived
                              ? l10n.noArchivedConversations
                              : _activeTab == _SidebarTab.temporary
                              ? (isVi
                                    ? 'Chưa có cuộc trò chuyện tạm thời'
                                    : 'No temporary chats')
                              : l10n.noConversations,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 16),
                      children: [
                        if (pinned.isNotEmpty) ...[
                          _sectionTitle(l10n.pinned),
                          ...pinned.map(_conversationTile),
                        ],
                        if (_activeTab == _SidebarTab.archived &&
                            unpinned.isNotEmpty) ...[
                          _sectionTitle(l10n.archived),
                          ...unpinned.map(_conversationTile),
                        ] else ...[
                          if (todayItems.isNotEmpty) ...[
                            _sectionTitle(l10n.today),
                            ...todayItems.map(_conversationTile),
                          ],
                          if (weekItems.isNotEmpty) ...[
                            _sectionTitle(l10n.last7Days),
                            ...weekItems.map(_conversationTile),
                          ],
                          if (olderItems.isNotEmpty) ...[
                            _sectionTitle(l10n.older),
                            ...olderItems.map(_conversationTile),
                          ],
                        ],
                      ],
                    ),
            ),
            if (widget.onOpenSkills != null || widget.onOpenSettings != null) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                child: Column(
                  children: [
                    if (widget.onOpenSkills != null)
                      ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        leading: const Icon(Icons.extension_outlined, size: 18),
                        title: const Text('Skills'),
                        onTap: widget.onOpenSkills,
                      ),
                    if (widget.onOpenSettings != null)
                      ListTile(
                        key: const ValueKey('sidebar-settings-btn'),
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        leading: const Icon(Icons.settings_outlined, size: 18),
                        title: Text(l10n.settings),
                        onTap: widget.onOpenSettings,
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
