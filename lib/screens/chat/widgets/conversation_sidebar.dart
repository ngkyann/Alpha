import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/conversation.dart';
import '../../../widgets/alpha_icons.dart';
import '../../../widgets/alpha_signature_icons.dart';

typedef RenameConversationCallback = void Function(String id, String title);

/// Active section rendered in the main pane (inline on Desktop/Web >= 850px).
enum WorkspaceSection { chat, storage, module, settings }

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
                else if (conversation.isBranch)
                  AlphaSignatureIcon.branch(
                    size: 17,
                    color: colorScheme.primary,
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
    final conversations = _filteredConversations;
    final pinned = conversations.where((item) => item.isPinned).toList();
    final unpinned = conversations.where((item) => !item.isPinned).toList();

    final now = _now;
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

    final listRows = <({String? header, Conversation? conv})>[];
    if (pinned.isNotEmpty) {
      listRows.add((header: l10n.pinned, conv: null));
      for (final c in pinned) {
        listRows.add((header: null, conv: c));
      }
    }
    if (_activeTab == _SidebarTab.archived && unpinned.isNotEmpty) {
      listRows.add((header: l10n.archived, conv: null));
      for (final c in unpinned) {
        listRows.add((header: null, conv: c));
      }
    } else {
      if (todayItems.isNotEmpty) {
        listRows.add((header: l10n.today, conv: null));
        for (final c in todayItems) {
          listRows.add((header: null, conv: c));
        }
      }
      if (weekItems.isNotEmpty) {
        listRows.add((header: l10n.last7Days, conv: null));
        for (final c in weekItems) {
          listRows.add((header: null, conv: c));
        }
      }
      if (olderItems.isNotEmpty) {
        listRows.add((header: l10n.older, conv: null));
        for (final c in olderItems) {
          listRows.add((header: null, conv: c));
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
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: listRows.length,
                      itemBuilder: (_, index) {
                        final row = listRows[index];
                        if (row.header != null) {
                          return _sectionTitle(row.header!);
                        }
                        return _conversationTile(row.conv!);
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
