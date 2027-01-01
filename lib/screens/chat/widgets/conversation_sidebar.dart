import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/conversation.dart';
import '../../../widgets/alpha_icons.dart';
import '../../../widgets/alpha_signature_icons.dart';

typedef RenameConversationCallback = void Function(String id, String title);

/// Active section rendered in the main pane (inline on Desktop/Web >= 850px).
enum WorkspaceSection { chat, storage, module, settings }

/// A single unified sidebar entry representing a root conversation and all of
/// its descendant branches (so branches appear grouped as 1 item outside).
class ConversationBranchGroup {
  final Conversation root;
  final List<Conversation> members;
  final int latestUpdatedAt;
  final bool isPinned;

  const ConversationBranchGroup({
    required this.root,
    required this.members,
    required this.latestUpdatedAt,
    required this.isPinned,
  });

  bool get hasBranches => members.length > 1;
}

/// Groups [conversations] by their highest ancestor present in the list
/// (cycle-safe, handles branch-of-branch nesting and orphaned branches).
List<ConversationBranchGroup> groupConversationsByBranch(
  List<Conversation> conversations,
) {
  if (conversations.isEmpty) return const [];
  final byId = {for (final c in conversations) c.id: c};

  String resolveRootId(Conversation c) {
    var current = c;
    final visited = <String>{current.id};
    while (current.isBranch) {
      final parentId = current.parentConversationId!;
      final parent = byId[parentId];
      if (parent == null || !visited.add(parent.id)) break;
      current = parent;
    }
    return current.id;
  }

  final membersByRoot = <String, List<Conversation>>{};
  for (final conv in conversations) {
    final rootId = resolveRootId(conv);
    membersByRoot.putIfAbsent(rootId, () => <Conversation>[]).add(conv);
  }

  final groups = <ConversationBranchGroup>[];
  for (final entry in membersByRoot.entries) {
    final members = List<Conversation>.from(entry.value)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final root = byId[entry.key] ?? members.first;
    var latestUpdated = root.updatedAt;
    var anyPinned = root.isPinned;
    for (final m in members) {
      if (m.updatedAt > latestUpdated) latestUpdated = m.updatedAt;
      if (m.isPinned) anyPinned = true;
    }
    groups.add(
      ConversationBranchGroup(
        root: root,
        members: members,
        latestUpdatedAt: latestUpdated,
        isPinned: anyPinned,
      ),
    );
  }

  groups.sort((a, b) => b.latestUpdatedAt.compareTo(a.latestUpdatedAt));
  return groups;
}

class ConversationSidebar extends StatefulWidget {
  final List<Conversation> conversations;
  final String? selectedConversationId;
  final WorkspaceSection activeSection;

  final VoidCallback onNewChat;
  final ValueChanged<Conversation> onSelect;
  final RenameConversationCallback onRename;
  final ValueChanged<Conversation> onArchive;
  final ValueChanged<Conversation> onPin;
  final ValueChanged<Conversation> onDelete;
  final VoidCallback? onClose;
  final VoidCallback? onOpenCommandPalette;
  final VoidCallback? onOpenStorage;
  final VoidCallback? onOpenModule;
  final VoidCallback? onOpenSettings;
  final ValueChanged<Conversation>? onExportConversation;
  final bool isDrawer;
  final DateTime? nowOverride;

  const ConversationSidebar({
    super.key,
    required this.conversations,
    required this.selectedConversationId,
    this.activeSection = WorkspaceSection.chat,
    required this.onNewChat,
    required this.onSelect,
    required this.onRename,
    required this.onArchive,
    required this.onPin,
    required this.onDelete,
    this.onClose,
    this.onOpenCommandPalette,
    this.onOpenStorage,
    this.onOpenModule,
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
  final Set<String> _expandedGroupIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DateTime get _now => widget.nowOverride ?? DateTime.now();

  List<Conversation> get _tabConversations {
    return widget.conversations.where((conversation) {
      switch (_activeTab) {
        case _SidebarTab.recent:
          return !conversation.isArchived;
        case _SidebarTab.archived:
          return conversation.isArchived;
        case _SidebarTab.temporary:
          return conversation.isTemporary && !conversation.isArchived;
      }
    }).toList();
  }

  List<ConversationBranchGroup> get _filteredGroups {
    final allGroups = groupConversationsByBranch(_tabConversations);
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return allGroups;
    return allGroups
        .where(
          (g) => g.members.any((m) => m.title.toLowerCase().contains(q)),
        )
        .toList(growable: false);
  }

  Future<void> _renameConversation(Conversation conversation) async {
    final l10n = AppLocalizations.of(context);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (_) => _RenameConversationDialog(
        initialTitle: conversation.title,
        dialogTitle: l10n.renameConversation,
        hintText: l10n.conversationName,
        cancelLabel: l10n.cancel,
        saveLabel: l10n.save,
      ),
    );

    if (!mounted || newTitle == null || newTitle.trim().isEmpty) {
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
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (mounted && confirmed == true) {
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

  Widget _conversationTile(
    Conversation conversation, {
    ConversationBranchGroup? group,
    bool isChildBranch = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final selected = conversation.id == widget.selectedConversationId;
    final groupHasSelected =
        group != null &&
        group.hasBranches &&
        group.members.any((m) => m.id == widget.selectedConversationId);
    final isHighlighted = selected || (!isChildBranch && groupHasSelected);
    final colorScheme = Theme.of(context).colorScheme;
    final now = _now;
    final isTemp = conversation.isTemporary;
    final expiringSoon = isTemp && conversation.isExpiringSoonAt(now);
    const warningAmber = Color(0xFFD97706);
    final hasBranches = !isChildBranch && (group?.hasBranches ?? false);
    final isExpanded =
        hasBranches &&
        (_expandedGroupIds.contains(group!.root.id) ||
            _query.trim().isNotEmpty);

    return Padding(
      padding: EdgeInsets.only(
        left: isChildBranch ? 24 : 6,
        right: 6,
        top: isChildBranch ? 1 : 2,
        bottom: isChildBranch ? 1 : 2,
      ),
      child: Material(
        color: isHighlighted
            ? (selected
                  ? colorScheme.secondaryContainer
                  : colorScheme.secondaryContainer.withValues(alpha: 0.55))
            : Colors.transparent,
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
                if (isTemp)
                  AlphaIcon(
                    AlphaIcons.hourglass,
                    size: 17,
                    color: expiringSoon ? warningAmber : colorScheme.primary,
                  )
                else if (conversation.isPinned)
                  AlphaIcon(
                    AlphaIcons.pin,
                    size: 17,
                    color: colorScheme.onSurfaceVariant,
                  )
                else if (hasBranches || isChildBranch || conversation.isBranch)
                  AlphaSignatureIcon.branch(
                    size: 17,
                    color: hasBranches || isHighlighted
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  )
                else
                  AlphaSignatureIcon.chatBubble(
                    size: 17,
                    color: colorScheme.onSurfaceVariant,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    conversation.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: isChildBranch ? 13 : null,
                      fontWeight: isHighlighted
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
                if (hasBranches)
                  InkWell(
                    key: ValueKey('branch-group-badge-${group!.root.id}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      setState(() {
                        if (_expandedGroupIds.contains(group.root.id)) {
                          _expandedGroupIds.remove(group.root.id);
                        } else {
                          _expandedGroupIds.add(group.root.id);
                        }
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer.withValues(
                          alpha: isExpanded ? 0.95 : 0.6,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AlphaSignatureIcon.branch(
                            size: 11,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${group.members.length}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.primary,
                                ),
                          ),
                          AlphaIcon(
                            isExpanded
                                ? AlphaIcons.chevronUp
                                : AlphaIcons.chevronDown,
                            size: 12,
                            color: colorScheme.primary,
                          ),
                        ],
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
                  icon: const AlphaIcon(AlphaIcons.more, size: 20),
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
                        leading: const AlphaIcon(AlphaIcons.edit),
                        title: Text(l10n.rename),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'pin',
                      child: ListTile(
                        dense: true,
                        leading: AlphaIcon(
                          conversation.isPinned
                              ? AlphaIcons.pinOff
                              : AlphaIcons.pin,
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
                        leading: AlphaIcon(
                          conversation.isArchived
                              ? AlphaIcons.unarchive
                              : AlphaIcons.archive,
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
                          leading: const AlphaIcon(AlphaIcons.fileDownload),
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
                        leading: const AlphaIcon(AlphaIcons.delete),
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
    final groups = _filteredGroups;
    final pinned = groups.where((item) => item.isPinned).toList();
    final unpinned = groups.where((item) => !item.isPinned).toList();

    final now = _now;
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(const Duration(days: 7));

    final todayItems = <ConversationBranchGroup>[];
    final weekItems = <ConversationBranchGroup>[];
    final olderItems = <ConversationBranchGroup>[];

    for (final group in unpinned) {
      final dt = DateTime.fromMillisecondsSinceEpoch(group.latestUpdatedAt);
      if (!dt.isBefore(todayStart)) {
        todayItems.add(group);
      } else if (!dt.isBefore(weekStart)) {
        weekItems.add(group);
      } else {
        olderItems.add(group);
      }
    }

    final listRows = <({String? header, ConversationBranchGroup? group})>[];
    if (pinned.isNotEmpty) {
      listRows.add((header: l10n.pinned, group: null));
      for (final g in pinned) {
        listRows.add((header: null, group: g));
      }
    }
    if (_activeTab == _SidebarTab.archived && unpinned.isNotEmpty) {
      listRows.add((header: l10n.archived, group: null));
      for (final g in unpinned) {
        listRows.add((header: null, group: g));
      }
    } else {
      if (todayItems.isNotEmpty) {
        listRows.add((header: l10n.today, group: null));
        for (final g in todayItems) {
          listRows.add((header: null, group: g));
        }
      }
      if (weekItems.isNotEmpty) {
        listRows.add((header: l10n.last7Days, group: null));
        for (final g in weekItems) {
          listRows.add((header: null, group: g));
        }
      }
      if (olderItems.isNotEmpty) {
        listRows.add((header: l10n.older, group: null));
        for (final g in olderItems) {
          listRows.add((header: null, group: g));
        }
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
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  if (widget.onOpenCommandPalette != null)
                    IconButton(
                      key: const ValueKey('sidebar-search-btn'),
                      tooltip: isVi ? 'Tìm kiếm (Ctrl + K)' : 'Search (Ctrl + K)',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      onPressed: widget.onOpenCommandPalette,
                      icon: const AlphaIcon(AlphaIcons.search, size: 18),
                    ),
                  IconButton(
                    key: const ValueKey('sidebar-collapse-btn'),
                    tooltip: l10n.closeSidebar,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    onPressed: widget.onClose,
                    icon: const AlphaSignatureIcon.sidebarToggle(size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: FilledButton.icon(
                onPressed: widget.onNewChat,
                icon: const AlphaSignatureIcon.newChat(size: 18),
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
            if (widget.onOpenStorage != null ||
                widget.onOpenModule != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                child: Column(
                  children: [
                    if (widget.onOpenStorage != null)
                      ListTile(
                        key: const ValueKey('sidebar-storage-btn'),
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        selected:
                            widget.activeSection == WorkspaceSection.storage,
                        selectedTileColor: colorScheme.secondaryContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        leading: const AlphaIcon(AlphaIcons.storage, size: 18),
                        title: Text(isVi ? 'Lưu trữ' : 'Storage'),
                        onTap: widget.onOpenStorage,
                      ),
                    if (widget.onOpenModule != null)
                      ListTile(
                        key: const ValueKey('sidebar-module-btn'),
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        selected:
                            widget.activeSection == WorkspaceSection.module,
                        selectedTileColor: colorScheme.secondaryContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        leading: const AlphaIcon(AlphaIcons.plugin, size: 18),
                        title: const Text('Module'),
                        onTap: widget.onOpenModule,
                      ),
                  ],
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
                  prefixIcon: const AlphaIcon(AlphaIcons.search, size: 19),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const AlphaIcon(AlphaIcons.close, size: 18),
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
              child: groups.isEmpty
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
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: listRows.length,
                      itemBuilder: (_, index) {
                        final row = listRows[index];
                        if (row.header != null) {
                          return _sectionTitle(row.header!);
                        }
                        final group = row.group!;
                        final isExpanded =
                            group.hasBranches &&
                            (_expandedGroupIds.contains(group.root.id) ||
                                _query.trim().isNotEmpty);
                        if (!isExpanded) {
                          return _conversationTile(group.root, group: group);
                        }
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _conversationTile(group.root, group: group),
                            Container(
                              margin: const EdgeInsets.only(
                                left: 20,
                                bottom: 4,
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  left: BorderSide(
                                    color: colorScheme.outlineVariant
                                        .withValues(alpha: 0.7),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final member in group.members)
                                    _conversationTile(
                                      member,
                                      group: group,
                                      isChildBranch: true,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
            if (widget.onOpenSettings != null) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                child: ListTile(
                  key: const ValueKey('sidebar-settings-btn'),
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  selected: widget.activeSection == WorkspaceSection.settings,
                  selectedTileColor: colorScheme.secondaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  leading: const AlphaIcon(AlphaIcons.settings, size: 18),
                  title: Text(l10n.settings),
                  onTap: widget.onOpenSettings,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RenameConversationDialog extends StatefulWidget {
  final String initialTitle;
  final String dialogTitle;
  final String hintText;
  final String cancelLabel;
  final String saveLabel;

  const _RenameConversationDialog({
    required this.initialTitle,
    required this.dialogTitle,
    required this.hintText,
    required this.cancelLabel,
    required this.saveLabel,
  });

  @override
  State<_RenameConversationDialog> createState() =>
      _RenameConversationDialogState();
}

class _RenameConversationDialogState extends State<_RenameConversationDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialTitle,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.dialogTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 80,
        decoration: InputDecoration(
          hintText: widget.hintText,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.saveLabel),
        ),
      ],
    );
  }
}

/// Compact ~60px icon-only rail shown when the Desktop/Web sidebar collapses.
class ConversationSidebarRail extends StatelessWidget {
  final List<Conversation> conversations;
  final String? selectedConversationId;
  final WorkspaceSection activeSection;
  final VoidCallback onExpand;
  final VoidCallback onNewChat;
  final VoidCallback? onOpenCommandPalette;
  final VoidCallback? onOpenStorage;
  final VoidCallback? onOpenModule;
  final VoidCallback? onOpenSettings;
  final ValueChanged<Conversation> onSelectConversation;

  const ConversationSidebarRail({
    super.key,
    required this.conversations,
    required this.selectedConversationId,
    this.activeSection = WorkspaceSection.chat,
    required this.onExpand,
    required this.onNewChat,
    this.onOpenCommandPalette,
    this.onOpenStorage,
    this.onOpenModule,
    this.onOpenSettings,
    required this.onSelectConversation,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final colors = Theme.of(context).colorScheme;

    final visibleRecent = conversations
        .where((c) => !c.isArchived)
        .take(5)
        .toList(growable: false);

    return Material(
      key: const ValueKey('sidebar-mini-rail'),
      color: colors.surfaceContainerLow,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Tooltip(
              message: isVi ? 'Mở rộng thanh bên' : 'Expand sidebar',
              child: InkWell(
                key: const ValueKey('rail-expand-logo-btn'),
                borderRadius: BorderRadius.circular(12),
                onTap: onExpand,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Image.asset(
                      'assets/images/alpha_logo.png',
                      width: 30,
                      height: 30,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => AlphaSignatureIcon.autoAi(
                        size: 24,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            IconButton(
              key: const ValueKey('rail-new-chat-btn'),
              tooltip: l10n.newConversation,
              onPressed: onNewChat,
              icon: AlphaSignatureIcon.newChat(
                size: 20,
                color: colors.primary,
              ),
            ),
            if (onOpenCommandPalette != null)
              IconButton(
                key: const ValueKey('rail-search-btn'),
                tooltip: isVi ? 'Tìm kiếm (Ctrl + K)' : 'Search (Ctrl + K)',
                onPressed: onOpenCommandPalette,
                icon: const AlphaIcon(AlphaIcons.search, size: 19),
              ),
            if (onOpenStorage != null)
              IconButton(
                key: const ValueKey('rail-storage-btn'),
                tooltip: isVi ? 'Lưu trữ' : 'Storage',
                isSelected: activeSection == WorkspaceSection.storage,
                style: IconButton.styleFrom(
                  backgroundColor: activeSection == WorkspaceSection.storage
                      ? colors.secondaryContainer
                      : Colors.transparent,
                ),
                onPressed: onOpenStorage,
                icon: const AlphaIcon(AlphaIcons.storage, size: 19),
              ),
            if (onOpenModule != null)
              IconButton(
                key: const ValueKey('rail-module-btn'),
                tooltip: 'Module',
                isSelected: activeSection == WorkspaceSection.module,
                style: IconButton.styleFrom(
                  backgroundColor: activeSection == WorkspaceSection.module
                      ? colors.secondaryContainer
                      : Colors.transparent,
                ),
                onPressed: onOpenModule,
                icon: const AlphaIcon(AlphaIcons.plugin, size: 19),
              ),
            if (visibleRecent.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Divider(height: 1),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  children: [
                    for (final conv in visibleRecent)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: IconButton(
                            key: ValueKey('rail-conv-${conv.id}'),
                            tooltip: conv.title,
                            isSelected: conv.id == selectedConversationId,
                            style: IconButton.styleFrom(
                              backgroundColor: conv.id == selectedConversationId
                                  ? colors.secondaryContainer
                                  : Colors.transparent,
                            ),
                            onPressed: () => onSelectConversation(conv),
                            icon: conv.isTemporary
                                ? AlphaIcon(
                                    AlphaIcons.hourglass,
                                    size: 18,
                                    color: colors.primary,
                                  )
                                : conv.isPinned
                                ? AlphaIcon(
                                    AlphaIcons.pin,
                                    size: 18,
                                    color: colors.onSurfaceVariant,
                                  )
                                : conv.isBranch
                                ? AlphaSignatureIcon.branch(
                                    size: 18,
                                    color: colors.primary,
                                  )
                                : AlphaSignatureIcon.chatBubble(
                                    size: 18,
                                    color: conv.id == selectedConversationId
                                        ? colors.onSecondaryContainer
                                        : colors.onSurfaceVariant,
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ] else
              const Spacer(),
            if (onOpenSettings != null) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: IconButton(
                  key: const ValueKey('rail-settings-btn'),
                  tooltip: l10n.settings,
                  isSelected: activeSection == WorkspaceSection.settings,
                  style: IconButton.styleFrom(
                    backgroundColor: activeSection == WorkspaceSection.settings
                        ? colors.secondaryContainer
                        : Colors.transparent,
                  ),
                  onPressed: onOpenSettings,
                  icon: const AlphaIcon(AlphaIcons.settings, size: 19),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
