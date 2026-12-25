import 'package:flutter/material.dart';

import '../models/conversation.dart';

/// Broadcasts live settings mutations (e.g. from the global Command Palette)
/// so open screens immediately refresh their displayed state.
class AppSettingsEvents {
  AppSettingsEvents._();

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void notifyChanged() {
    revision.value++;
  }
}

/// Callbacks exposed by the active [ChatScreen] so the global Command Palette
/// and root Esc handler can trigger chat-scoped actions from anywhere.
class CommandPaletteChatDelegate {
  final VoidCallback toggleSidebar;
  final VoidCallback attachFile;
  final VoidCallback searchMessages;
  final VoidCallback newConversation;
  final VoidCallback deleteConversation;
  final VoidCallback branchLastPrompt;
  final VoidCallback compressContext;
  final VoidCallback exportJson;
  final VoidCallback importJson;
  final VoidCallback showKeymap;
  final List<Conversation> Function() getConversations;
  final Future<void> Function(Conversation conversation) openConversation;
  final bool Function() hasMessages;
  final bool Function() canCompress;
  final bool Function() isSending;
  final bool Function()? closeEmbeddedView;

  const CommandPaletteChatDelegate({
    required this.toggleSidebar,
    required this.attachFile,
    required this.searchMessages,
    required this.newConversation,
    required this.deleteConversation,
    required this.branchLastPrompt,
    required this.compressContext,
    required this.exportJson,
    required this.importJson,
    required this.showKeymap,
    required this.getConversations,
    required this.openConversation,
    required this.hasMessages,
    required this.canCompress,
    required this.isSending,
    this.closeEmbeddedView,
  });
}

/// Singleton coordinator connecting the root keyboard host, Navigator,
/// active [ChatScreen], and global Command Palette overlay.
class CommandPaletteController {
  CommandPaletteController._();

  static final CommandPaletteController instance = CommandPaletteController._();

  GlobalKey<NavigatorState>? _navigatorKey;
  CommandPaletteChatDelegate? _chatDelegate;
  bool _hasHost = false;
  bool _isOpen = false;
  Future<void> Function(BuildContext context)? _presenter;

  bool get hasHost => _hasHost;
  bool get isOpen => _isOpen;
  GlobalKey<NavigatorState>? get navigatorKey => _navigatorKey;
  CommandPaletteChatDelegate? get chatDelegate => _chatDelegate;

  void attachHost({
    required GlobalKey<NavigatorState> navigatorKey,
    required Future<void> Function(BuildContext context) presenter,
  }) {
    _navigatorKey = navigatorKey;
    _presenter = presenter;
    _hasHost = true;
  }

  void detachHost(GlobalKey<NavigatorState> navigatorKey) {
    if (_navigatorKey == navigatorKey) {
      _navigatorKey = null;
      _presenter = null;
      _hasHost = false;
      _isOpen = false;
    }
  }

  void registerChatDelegate(CommandPaletteChatDelegate delegate) {
    _chatDelegate = delegate;
  }

  void unregisterChatDelegate(CommandPaletteChatDelegate delegate) {
    if (identical(_chatDelegate, delegate)) {
      _chatDelegate = null;
    }
  }

  void markOpen(bool open) {
    _isOpen = open;
  }

  Future<void> toggle() async {
    final nav = _navigatorKey?.currentState;
    final ctx = _navigatorKey?.currentContext;
    if (nav == null || ctx == null || _presenter == null) return;

    if (_isOpen) {
      if (nav.canPop()) {
        nav.pop();
      }
      return;
    }

    await _presenter!(ctx);
  }
}
