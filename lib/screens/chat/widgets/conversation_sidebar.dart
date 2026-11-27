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
  });

  @override
  State<ConversationSidebar> createState() => _ConversationSidebarState();
}

class _ConversationSidebarState extends State<ConversationSidebar> {
  final TextEditingController _searchController = TextEditingController();

  bool _showArchived = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Conversation> get _filteredConversations {
    return widget.conversations.where((conversation) {
      if (conversation.isArchived != _showArchived) {
        return false;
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
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _conversationTile(Conversation conversation) {
    final l10n = AppLocalizations.of(context);

    final selected = conversation.id == widget.selectedConversationId;

    final colorScheme = Theme.of(context).colorScheme;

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
                  conversation.isPinned
                      ? Icons.push_pin_outlined
                      : Icons.chat_bubble_outline,
                  size: 17,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    conversation.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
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
                        break;

                      case 'pin':
                        widget.onPin(conversation);
                        break;

                      case 'archive':
                        widget.onArchive(conversation);
                        break;

                      case 'delete':
                        _confirmDelete(conversation);
                        break;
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
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.delete_outline),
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

    final recent = conversations.where((item) => !item.isPinned).toList();

    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Alpha',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.closeSidebar,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: FilledButton.icon(
                onPressed: widget.onNewChat,
                icon: const Icon(Icons.edit_square),
                label: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(l10n.newConversation),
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
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.chat_outlined),
                    label: Text(l10n.recent),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.archive_outlined),
                    label: Text(l10n.saved),
                  ),
                ],
                selected: {_showArchived},
                onSelectionChanged: (selection) {
                  setState(() {
                    _showArchived = selection.first;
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
                              : _showArchived
                              ? l10n.noArchivedConversations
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
                        if (recent.isNotEmpty) ...[
                          _sectionTitle(
                            _showArchived ? l10n.archived : l10n.recent,
                          ),
                          ...recent.map(_conversationTile),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
