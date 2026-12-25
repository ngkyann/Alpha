import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../core/locale_manager.dart';
import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/api_key_account.dart';
import '../models/conversation.dart';
import '../screens/api_bridge_screen.dart';
import '../screens/model_stats_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/skills_hub_screen.dart';
import '../services/api_key_pool_service.dart';
import '../services/app_command_palette.dart';
import '../services/keyboard_shortcuts_service.dart';
import '../services/settings_service.dart';
import 'alpha_icons.dart';

/// Opens the app-wide Command Palette overlay (`Ctrl + K`).
Future<void> showCommandPaletteDialog(BuildContext context) async {
  final controller = CommandPaletteController.instance;
  if (controller.isOpen) return;
  controller.markOpen(true);
  try {
    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss command palette',
      barrierColor: Colors.black54,
      transitionDuration: MediaQuery.maybeDisableAnimationsOf(context) == true
          ? Duration.zero
          : const Duration(milliseconds: 140),
      pageBuilder: (dialogContext, _, _) => const _CommandPaletteModal(),
      transitionBuilder: (dialogContext, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  } finally {
    controller.markOpen(false);
  }
}

enum _PaletteItemKind { setting, page, action, conversation, help }

class _PaletteEntry {
  final String id;
  final _PaletteItemKind kind;
  final AlphaGlyph icon;
  final String title;
  final String subtitle;
  final List<String> keywords;
  final String? shortcut;
  final VoidCallback? onInvoke;
  final Widget Function(BuildContext context)? trailingBuilder;
  final bool closeOnInvoke;

  const _PaletteEntry({
    required this.id,
    required this.kind,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.keywords = const [],
    this.shortcut,
    this.onInvoke,
    this.trailingBuilder,
    this.closeOnInvoke = true,
  });
}

class _CommandPaletteModal extends StatefulWidget {
  const _CommandPaletteModal();

  @override
  State<_CommandPaletteModal> createState() => _CommandPaletteModalState();
}

class _CommandPaletteModalState extends State<_CommandPaletteModal> {
  final _queryController = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();

  final _settingsService = SettingsService();
  final _poolService = ApiKeyPoolService();
  final _shortcutsService = KeyboardShortcutsService();
  final _themeManager = ThemeManager();
  final _localeManager = LocaleManager();

  bool _loading = true;
  bool _showHelp = false;
  int _selectedIndex = 0;
  String _lastQuery = '';

  Map<String, String> _shortcuts = KeyboardShortcutsService.defaultMap();
  bool _autoRecall = true;
  bool _autoBranch = false;
  bool _concisePrompt = false;
  bool _freeOnly = false;
  String _aiMode = AiConstants.autoMode;
  KeyTierPreference _keyTier = KeyTierPreference.autoBySensitivity;
  RotationStrategy _rotation = RotationStrategy.smartFallback;
  List<Conversation> _conversations = const [];

  @override
  void initState() {
    super.initState();
    _loadState();
    _queryController.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _queryController.removeListener(_onQueryChanged);
    _queryController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadState() async {
    final results = await Future.wait([
      _shortcutsService.load(),
      _settingsService.getAutoRecallEnabled(),
      _settingsService.getAutoBranchEnabled(),
      _settingsService.getConciseSystemPrompt(),
      _settingsService.getFreeModelsOnlyFilter(),
      _settingsService.getAiMode(),
      _poolService.loadKeyTierPreference(),
      _poolService.loadRotationStrategy(),
    ]);

    final delegate = CommandPaletteController.instance.chatDelegate;
    if (!mounted) return;
    setState(() {
      _shortcuts = results[0] as Map<String, String>;
      _autoRecall = results[1] as bool;
      _autoBranch = results[2] as bool;
      _concisePrompt = results[3] as bool;
      _freeOnly = results[4] as bool;
      _aiMode = results[5] as String;
      _keyTier = results[6] as KeyTierPreference;
      _rotation = results[7] as RotationStrategy;
      _conversations = delegate?.getConversations() ?? const [];
      _loading = false;
    });
  }

  void _onQueryChanged() {
    final q = _queryController.text.trim();
    if (q == _lastQuery) return;
    _lastQuery = q;
    if (_showHelp && q.isNotEmpty && q != '?' && q.toLowerCase() != 'help') {
      setState(() {
        _showHelp = false;
        _selectedIndex = 0;
      });
      return;
    }
    setState(() => _selectedIndex = 0);
  }

  static String _fold(String input) {
    final lower = input.toLowerCase();
    const map = <String, String>{
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(map[ch] ?? ch);
    }
    return buffer.toString().replaceAll(RegExp(r'[-_]+'), ' ');
  }

  bool _matches(_PaletteEntry entry, String query) {
    final normalized = _fold(query).trim();
    if (normalized.isEmpty) return true;
    final tokens = normalized.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    final haystack = _fold(
      [
        entry.title,
        entry.subtitle,
        entry.shortcut ?? '',
        ...entry.keywords,
      ].join(' '),
    );
    return tokens.every(haystack.contains);
  }

  NavigatorState? get _rootNav =>
      CommandPaletteController.instance.navigatorKey?.currentState ??
      Navigator.maybeOf(context, rootNavigator: true);

  void _closePalette() {
    final nav = _rootNav;
    if (nav != null && nav.canPop()) {
      nav.pop();
    }
  }

  void _openPage(Widget screen) {
    final nav = _rootNav;
    if (nav == null) return;
    nav.pop(); // Close palette.
    if (nav.canPop()) {
      nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => screen));
    } else {
      nav.push(MaterialPageRoute<void>(builder: (_) => screen));
    }
  }

  void _goHomeChat() {
    final nav = _rootNav;
    if (nav == null) return;
    nav.popUntil((route) => route.isFirst);
  }

  void _runChatAction(VoidCallback callback) {
    final nav = _rootNav;
    if (nav == null) return;
    nav.popUntil((route) => route.isFirst);
    WidgetsBinding.instance.addPostFrameCallback((_) => callback());
  }

  Future<void> _setAutoRecall(bool value) async {
    await _settingsService.saveAutoRecallEnabled(value);
    AppSettingsEvents.notifyChanged();
    if (mounted) setState(() => _autoRecall = value);
  }

  Future<void> _setAutoBranch(bool value) async {
    await _settingsService.saveAutoBranchEnabled(value);
    AppSettingsEvents.notifyChanged();
    if (mounted) setState(() => _autoBranch = value);
  }

  Future<void> _setConcisePrompt(bool value) async {
    await _settingsService.saveConciseSystemPrompt(value);
    AppSettingsEvents.notifyChanged();
    if (mounted) setState(() => _concisePrompt = value);
  }

  Future<void> _setFreeOnly(bool value) async {
    await _settingsService.saveFreeModelsOnlyFilter(value);
    AppSettingsEvents.notifyChanged();
    if (mounted) setState(() => _freeOnly = value);
  }

  Future<void> _setAiMode(String mode) async {
    await _settingsService.saveAiMode(mode);
    AppSettingsEvents.notifyChanged();
    if (mounted) setState(() => _aiMode = mode);
  }

  Future<void> _setKeyTier(KeyTierPreference tier) async {
    await _poolService.saveKeyTierPreference(tier);
    AppSettingsEvents.notifyChanged();
    if (mounted) setState(() => _keyTier = tier);
  }

  Future<void> _setRotation(RotationStrategy strategy) async {
    await _poolService.saveRotationStrategy(strategy);
    AppSettingsEvents.notifyChanged();
    if (mounted) setState(() => _rotation = strategy);
  }

  List<_PaletteEntry> _buildEntries(AppLocalizations l10n, bool isVi) {
    final delegate = CommandPaletteController.instance.chatDelegate;
    final activeTheme = _themeManager.themeMode.value;
    final activeLocale = Localizations.localeOf(context).languageCode;

    final entries = <_PaletteEntry>[
      // ---- Quick Settings (Inline Interactive) ----
      _PaletteEntry(
        id: 'setting-auto-recall',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.reasoning,
        title: 'Auto-Recall',
        subtitle: isVi
            ? 'Tự nạp ngữ cảnh & bộ nhớ liên quan khi gửi/gọi lại prompt'
            : 'Automatically attach relevant memory when sending or recalling',
        keywords: const [
          'auto-recall',
          'auto recall',
          'recall',
          'memory',
          'bo nho',
          'nho lai',
          'setting',
          'cai dat',
        ],
        closeOnInvoke: false,
        onInvoke: () => _setAutoRecall(!_autoRecall),
        trailingBuilder: (_) => Switch(
          key: const ValueKey('palette-switch-auto-recall'),
          value: _autoRecall,
          onChanged: _setAutoRecall,
        ),
      ),
      _PaletteEntry(
        id: 'setting-auto-branch',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.branch,
        title: 'Auto-Branch',
        subtitle: isVi
            ? 'Tạo nhánh mới khi sửa/gọi lại prompt thay vì ghi đè'
            : 'Create a sibling branch on edit/recall instead of overwriting',
        keywords: const [
          'auto-branch',
          'auto branch',
          'branch',
          'nhanh',
          'a/b',
          'version',
          'setting',
        ],
        closeOnInvoke: false,
        onInvoke: () => _setAutoBranch(!_autoBranch),
        trailingBuilder: (_) => Switch(
          key: const ValueKey('palette-switch-auto-branch'),
          value: _autoBranch,
          onChanged: _setAutoBranch,
        ),
      ),
      _PaletteEntry(
        id: 'setting-concise-prompt',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.shortText,
        title: isVi ? 'System prompt ngắn gọn' : 'Concise System Prompt',
        subtitle: isVi
            ? 'Gửi chỉ dẫn hệ thống rút gọn để tiết kiệm token'
            : 'Use a minimal system instruction to save input tokens',
        keywords: const [
          'concise',
          'system prompt',
          'prompt',
          'ngan gon',
          'rut gon',
          'token',
          'setting',
        ],
        closeOnInvoke: false,
        onInvoke: () => _setConcisePrompt(!_concisePrompt),
        trailingBuilder: (_) => Switch(
          key: const ValueKey('palette-switch-concise-prompt'),
          value: _concisePrompt,
          onChanged: _setConcisePrompt,
        ),
      ),
      _PaletteEntry(
        id: 'setting-free-only',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.moneyOff,
        title: isVi ? 'Chỉ model miễn phí' : 'Free Models Only',
        subtitle: isVi
            ? 'Lọc chỉ dùng các model miễn phí trong danh sách'
            : 'Restrict routing to free models only',
        keywords: const [
          'free',
          'mien phi',
          'paid',
          'only free',
          'chi free',
          'filter',
          'setting',
        ],
        closeOnInvoke: false,
        onInvoke: () => _setFreeOnly(!_freeOnly),
        trailingBuilder: (_) => Switch(
          key: const ValueKey('palette-switch-free-only'),
          value: _freeOnly,
          onChanged: _setFreeOnly,
        ),
      ),
      _PaletteEntry(
        id: 'setting-ai-mode',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.controls,
        title: isVi ? 'Chế độ AI' : 'AI Mode',
        subtitle: kIsWeb
            ? (isVi ? 'Tự động • Thủ công' : 'Auto • Manual')
            : (isVi ? 'Tự động • Thủ công • Local' : 'Auto • Manual • Local'),
        keywords: [
          'ai mode',
          'mode',
          'auto',
          'manual',
          if (!kIsWeb) 'local',
          if (!kIsWeb) 'offline',
          'che do',
          'tu dong',
          'thu cong',
        ],
        closeOnInvoke: false,
        trailingBuilder: (_) => _MiniChoiceRow<String>(
          current: _aiMode,
          items: [
            (AiConstants.autoMode, isVi ? 'Tự động' : 'Auto'),
            (AiConstants.manualMode, isVi ? 'Thủ công' : 'Manual'),
            if (!kIsWeb) (AiConstants.offlineMode, 'Local'),
          ],
          onSelect: _setAiMode,
        ),
      ),
      _PaletteEntry(
        id: 'setting-theme',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.palette,
        title: isVi ? 'Giao diện (Theme)' : 'Theme',
        subtitle: isVi
            ? 'Hệ thống • Sáng • Tối • Xám • 4 mùa'
            : 'System • Light • Dark • Gray • Seasonal',
        keywords: const [
          'theme',
          'appearance',
          'system',
          'light',
          'dark',
          'gray',
          'seasonal',
          '4 mua',
          'winter',
          'snow',
          'giao dien',
          'sang',
          'toi',
          'xam',
          'he thong',
          'tuyet',
        ],
        closeOnInvoke: false,
        trailingBuilder: (_) => _MiniChoiceRow<AppThemeMode>(
          current: activeTheme,
          items: [
            (AppThemeMode.system, isVi ? 'Hệ thống' : 'System'),
            (AppThemeMode.light, isVi ? 'Sáng' : 'Light'),
            (AppThemeMode.dark, isVi ? 'Tối' : 'Dark'),
            (AppThemeMode.gray, isVi ? 'Xám' : 'Gray'),
      (AppThemeMode.seasonal, isVi ? '4 mùa' : 'Seasonal'),
          ],
          onSelect: (m) async {
            await _themeManager.setTheme(m);
            AppSettingsEvents.notifyChanged();
            if (mounted) setState(() {});
          },
        ),
      ),
      _PaletteEntry(
        id: 'setting-language',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.language,
        title: isVi ? 'Ngôn ngữ' : 'Language',
        subtitle: isVi ? 'Tiếng Việt • English' : 'Vietnamese • English',
        keywords: const [
          'language',
          'locale',
          'ngon ngu',
          'vietnamese',
          'tieng viet',
          'english',
          'en',
          'vi',
        ],
        closeOnInvoke: false,
        trailingBuilder: (_) => _MiniChoiceRow<String>(
          current: activeLocale,
          items: const [
            ('vi', 'VI'),
            ('en', 'EN'),
          ],
          onSelect: (code) async {
            await _localeManager.setLocale(Locale(code));
            AppSettingsEvents.notifyChanged();
            if (mounted) setState(() {});
          },
        ),
      ),
      _PaletteEntry(
        id: 'setting-key-tier',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.layers,
        title: isVi ? 'Điều phối 2 ngăn key' : 'Key Tier Routing',
        subtitle: isVi
            ? 'Tự phân • Ngăn 1 • Chỉ Paid'
            : 'Auto • Slot 1 • Paid Only',
        keywords: const [
          'key tier',
          'tier',
          'slot',
          'ngan',
          'paid',
          'free',
          'routing',
          '2 ngan',
        ],
        closeOnInvoke: false,
        trailingBuilder: (_) => _MiniChoiceRow<KeyTierPreference>(
          current: _keyTier,
          items: [
            (KeyTierPreference.autoBySensitivity, isVi ? 'Tự phân' : 'Auto'),
            (KeyTierPreference.preferGeneralFree, isVi ? 'Ngăn 1' : 'Slot 1'),
            (KeyTierPreference.preferPaid, 'Paid'),
          ],
          onSelect: _setKeyTier,
        ),
      ),
      _PaletteEntry(
        id: 'setting-rotation',
        kind: _PaletteItemKind.setting,
        icon: AlphaIcons.sync,
        title: isVi ? 'Chiến lược xoay key' : 'Rotation Strategy',
        subtitle: isVi
            ? 'Fallback • Xoay đều • Ưu tiên'
            : 'Fallback • Round-Robin • Priority',
        keywords: const [
          'rotation',
          'strategy',
          'fallback',
          'round robin',
          'round-robin',
          'priority',
          'xoay',
          'uu tien',
        ],
        closeOnInvoke: false,
        trailingBuilder: (_) => _MiniChoiceRow<RotationStrategy>(
          current: _rotation,
          items: [
            (RotationStrategy.smartFallback, 'Fallback'),
            (RotationStrategy.roundRobin, isVi ? 'Xoay đều' : 'Round-Robin'),
            (RotationStrategy.priorityOrder, isVi ? 'Ưu tiên' : 'Priority'),
          ],
          onSelect: _setRotation,
        ),
      ),

      // ---- Pages / Navigation ----
      _PaletteEntry(
        id: 'page-chat',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.chatBubble,
        title: isVi ? 'Trang chính (Chat)' : 'Chat Home',
        subtitle: isVi
            ? 'Quay lại màn hình trò chuyện chính'
            : 'Return to the main conversation screen',
        keywords: const ['chat', 'home', 'main', 'trang chinh', 'hoi thoai'],
        onInvoke: _goHomeChat,
      ),
      _PaletteEntry(
        id: 'page-settings-keys',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.key,
        title: isVi ? 'Cài đặt → API key' : 'Settings → API Keys',
        subtitle: isVi
            ? 'Quản lý nhà cung cấp, thêm/xóa & kiểm tra key'
            : 'Manage providers, keys, and validation',
        keywords: const ['settings', 'cai dat', 'api', 'key', 'provider', 'nha cung cap'],
        onInvoke: () => _openPage(const SettingsScreen(initialCategoryIndex: 0)),
      ),
      _PaletteEntry(
        id: 'page-settings-ai',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.sparkles,
        title: isVi ? 'Cài đặt → AI & bộ nhớ' : 'Settings → AI & Memory',
        subtitle: isVi
            ? 'Auto-Recall, Auto-Branch, bộ nhớ dài hạn & điều phối'
            : 'Auto-Recall, Auto-Branch, memory, and routing',
        keywords: const ['settings', 'cai dat', 'ai', 'memory', 'bo nho', 'recall', 'branch'],
        onInvoke: () => _openPage(const SettingsScreen(initialCategoryIndex: 1)),
      ),
      _PaletteEntry(
        id: 'page-settings-shortcuts',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.keyboard,
        title: isVi ? 'Cài đặt → Lệnh tắt & phím tắt' : 'Settings → Shortcuts',
        subtitle: isVi
            ? 'Tùy chỉnh lệnh prompt /... và tổ hợp phím tắt'
            : 'Customize /command shortcuts and key bindings',
        keywords: const ['settings', 'cai dat', 'shortcuts', 'lenh tat', 'phim tat', 'keymap'],
        onInvoke: () => _openPage(const SettingsScreen(initialCategoryIndex: 2)),
      ),
      _PaletteEntry(
        id: 'page-settings-theme',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.palette,
        title: isVi ? 'Cài đặt → Giao diện' : 'Settings → Theme',
        subtitle: isVi
            ? 'Theme, 4 mùa, bộ icon, cỡ chữ và ngôn ngữ'
            : 'Theme, seasonal, icon packs, text size, and language',
        keywords: const [
          'settings',
          'cai dat',
          'theme',
          'giao dien',
          'seasonal',
          '4 mua',
          'winter',
          'snow',
          'tuyet',
          'icon',
          'font',
        ],
        onInvoke: () => _openPage(const SettingsScreen(initialCategoryIndex: 3)),
      ),
      _PaletteEntry(
        id: 'page-settings-policies',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.policy,
        title: isVi ? 'Cài đặt → Chính sách' : 'Settings → Policies',
        subtitle: isVi
            ? 'Phiên bản ATL, quyền riêng tư và điều khoản'
            : 'ATL version, privacy policy, and terms',
        keywords: const ['settings', 'cai dat', 'policy', 'policies', 'chinh sach', 'license', 'terms'],
        onInvoke: () => _openPage(const SettingsScreen(initialCategoryIndex: 4)),
      ),
      _PaletteEntry(
        id: 'page-stats',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.analytics,
        title: isVi ? 'Thống kê model' : 'Model Analytics',
        subtitle: isVi
            ? 'Bảng xếp hạng hiệu năng & điểm P/P của model'
            : 'Model performance and P/P score rankings',
        keywords: const ['stats', 'analytics', 'thong ke', 'p/p', 'model', 'chart'],
        shortcut: _shortcuts['stats'],
        onInvoke: () => _openPage(const ModelStatsScreen()),
      ),
      _PaletteEntry(
        id: 'page-skills',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.plugin,
        title: isVi ? 'Skills & Memory' : 'Skills & Memory',
        subtitle: isVi
            ? 'Quản lý kỹ năng SKILL.md, tìm kiếm & tải thêm'
            : 'Manage SKILL.md modules and discover skills',
        keywords: const ['skills', 'skill', 'ky nang', 'claude', 'memory', 'hub'],
        shortcut: _shortcuts['skills'],
        onInvoke: () => _openPage(const SkillsHubScreen()),
      ),
      _PaletteEntry(
        id: 'page-api-bridge',
        kind: _PaletteItemKind.page,
        icon: AlphaIcons.hub,
        title: isVi ? 'Cổng API cục bộ' : 'Local API Gateway',
        subtitle: isVi
            ? 'HTTP server chuẩn OpenAI nội bộ (127.0.0.1:11480)'
            : 'Local OpenAI-compatible HTTP gateway (127.0.0.1:11480)',
        keywords: const ['api bridge', 'api gateway', 'local api', 'server', 'cong api', '11480'],
        onInvoke: () => _openPage(const ApiBridgeScreen()),
      ),

      // ---- Help ----
      _PaletteEntry(
        id: 'help-directory',
        kind: _PaletteItemKind.help,
        icon: AlphaIcons.help,
        title: isVi
            ? 'Trợ giúp (Help) — Danh sách trang & hành động'
            : 'Help — Pages, Actions & Shortcuts Directory',
        subtitle: isVi
            ? 'Xem toàn bộ tên trang, cài đặt nhanh, hành động & phím tắt'
            : 'Browse every page name, quick setting, action, and shortcut',
        keywords: const ['help', '?', 'tro giup', 'huong dan', 'guide', 'commands', 'list'],
        closeOnInvoke: false,
        onInvoke: () => setState(() {
          _showHelp = true;
          _selectedIndex = 0;
        }),
      ),

      // ---- Chat Actions ----
      if (delegate != null) ...[
        _PaletteEntry(
          id: 'action-new',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.newChat,
          title: isVi ? 'Cuộc trò chuyện mới' : 'New Conversation',
          subtitle: isVi
              ? 'Mở một cuộc trò chuyện trống mới'
              : 'Open a fresh blank conversation',
          keywords: const ['new', 'open', 'moi', 'tao moi', 'conversation'],
          shortcut: _shortcuts['new'],
          onInvoke: () => _runChatAction(delegate.newConversation),
        ),
        _PaletteEntry(
          id: 'action-file',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.uploadFile,
          title: isVi ? 'Tải tệp lên (Upload)' : 'Upload File',
          subtitle: isVi
              ? 'Đính kèm tài liệu hoặc ảnh vào tin nhắn'
              : 'Attach documents or images to your prompt',
          keywords: const ['file', 'upload', 'attach', 'tep', 'tai len', 'dinh kem'],
          shortcut: _shortcuts['file'],
          onInvoke: () => _runChatAction(delegate.attachFile),
        ),
        _PaletteEntry(
          id: 'action-search',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.search,
          title: isVi ? 'Tìm tin nhắn' : 'Find Messages',
          subtitle: isVi
              ? 'Tìm kiếm trong cuộc trò chuyện hiện tại'
              : 'Search within the active conversation',
          keywords: const ['search', 'find', 'tim', 'tim kiem', 'tin nhan'],
          shortcut: _shortcuts['search'],
          onInvoke: () => _runChatAction(delegate.searchMessages),
        ),
        _PaletteEntry(
          id: 'action-branch',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.fork,
          title: isVi
              ? 'Rẽ nhánh từ prompt cuối cùng'
              : 'Branch from Last Prompt',
          subtitle: isVi
              ? 'Tạo nhánh hội thoại mới từ prompt người dùng cuối'
              : 'Create a conversation branch from the last user prompt',
          keywords: const ['branch', 'nhanh', 're nhanh', 'tao nhanh', 'fork'],
          shortcut: _shortcuts['branch'],
          onInvoke: () => _runChatAction(delegate.branchLastPrompt),
        ),
        _PaletteEntry(
          id: 'action-compress',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.compress,
          title: isVi ? 'Nén ngữ cảnh' : 'Compress Context',
          subtitle: isVi
              ? 'Tóm tắt lịch sử để giải phóng cửa sổ ngữ cảnh'
              : 'Summarize history to free up context tokens',
          keywords: const ['compress', 'nen', 'ngu canh', 'context', 'tom tat'],
          shortcut: _shortcuts['compress'],
          onInvoke: () => _runChatAction(delegate.compressContext),
        ),
        _PaletteEntry(
          id: 'action-export',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.fileDownload,
          title: isVi ? 'Xuất hội thoại JSON' : 'Export Conversation JSON',
          subtitle: isVi
              ? 'Lưu cuộc trò chuyện hiện tại ra file .json'
              : 'Save the current conversation as a .json file',
          keywords: const ['export', 'json', 'xuat', 'backup', 'sao luu'],
          shortcut: _shortcuts['export'],
          onInvoke: () => _runChatAction(delegate.exportJson),
        ),
        _PaletteEntry(
          id: 'action-import',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.fileUpload,
          title: isVi ? 'Nhập hội thoại JSON' : 'Import Conversation JSON',
          subtitle: isVi
              ? 'Khôi phục hội thoại từ file .json đã lưu'
              : 'Restore conversations from a saved .json file',
          keywords: const ['import', 'json', 'nhap', 'restore', 'khoi phuc'],
          onInvoke: () => _runChatAction(delegate.importJson),
        ),
        _PaletteEntry(
          id: 'action-delete',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.delete,
          title: isVi ? 'Xóa cuộc trò chuyện' : 'Delete Conversation',
          subtitle: isVi
              ? 'Xóa lịch sử cuộc trò chuyện hiện tại'
              : 'Delete the active conversation history',
          keywords: const ['delete', 'clear', 'xoa', 'remove'],
          shortcut: _shortcuts['delete'],
          onInvoke: () => _runChatAction(delegate.deleteConversation),
        ),
        _PaletteEntry(
          id: 'action-sidebar',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.sidebar,
          title: isVi ? 'Đóng/mở thanh bên' : 'Toggle Sidebar',
          subtitle: isVi
              ? 'Ẩn hoặc hiện danh sách hội thoại'
              : 'Show or hide the conversation sidebar',
          keywords: const ['sidebar', 'thanh ben', 'drawer', 'toggle'],
          shortcut: _shortcuts['sidebar'],
          onInvoke: () => _runChatAction(delegate.toggleSidebar),
        ),
        _PaletteEntry(
          id: 'action-keymap',
          kind: _PaletteItemKind.action,
          icon: AlphaIcons.keyboard,
          title: l10n.keyboardShortcutsTitle,
          subtitle: isVi
              ? 'Xem toàn bộ phím tắt hiện tại'
              : 'View all active keyboard shortcuts',
          keywords: const ['keymap', 'shortcuts', 'phim tat', 'hotkeys'],
          shortcut: _shortcuts['keymap'],
          onInvoke: () => _runChatAction(delegate.showKeymap),
        ),
      ],

      // ---- Recent Conversations ----
      for (final conv in _conversations.take(15))
        _PaletteEntry(
          id: 'conv-${conv.id}',
          kind: _PaletteItemKind.conversation,
          icon: AlphaIcons.history,
          title: conv.title,
          subtitle: isVi ? 'Cuộc trò chuyện đã lưu' : 'Saved conversation',
          keywords: [conv.title, 'chat', 'conversation', 'hoi thoai'],
          onInvoke: delegate == null
              ? null
              : () => _runChatAction(() => delegate.openConversation(conv)),
        ),
    ];

    return entries;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    if (KeyboardShortcutsService.isUnmodifiedEscape(event)) {
      if (_showHelp) {
        setState(() => _showHelp = false);
      } else {
        _closePalette();
      }
      return KeyEventResult.handled;
    }

    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final query = _queryController.text.trim();
    final filtered = _buildEntries(l10n, isVi)
        .where((e) => _matches(e, query))
        .toList();

    if (!_showHelp && event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (filtered.isNotEmpty) {
        final next = (_selectedIndex + 1) % filtered.length;
        setState(() => _selectedIndex = next);
        if (_scrollController.hasClients) {
          final target = (next * 56.0).clamp(
            0.0,
            _scrollController.position.maxScrollExtent,
          );
          _scrollController.jumpTo(target);
        }
      }
      return KeyEventResult.handled;
    }
    if (!_showHelp && event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (filtered.isNotEmpty) {
        final prev = (_selectedIndex - 1 + filtered.length) % filtered.length;
        setState(() => _selectedIndex = prev);
        if (_scrollController.hasClients) {
          final target = (prev * 56.0).clamp(
            0.0,
            _scrollController.position.maxScrollExtent,
          );
          _scrollController.jumpTo(target);
        }
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final helpRequested = query == '?' || query.toLowerCase() == 'help';
      if (helpRequested) {
        setState(() => _showHelp = true);
        return KeyEventResult.handled;
      }
      if (!_showHelp && filtered.isNotEmpty) {
        final idx = _selectedIndex.clamp(0, filtered.length - 1);
        final item = filtered[idx];
        item.onInvoke?.call();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildShortcutChip(ColorScheme scheme, String combo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        combo,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _buildHelpSection({
    required BuildContext context,
    required ColorScheme scheme,
    required String heading,
    required List<_PaletteEntry> items,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            heading,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: scheme.primary,
              letterSpacing: 0.3,
            ),
          ),
        ),
        for (final entry in items) _buildEntryTile(context, scheme, entry, false),
      ],
    );
  }

  Widget _buildHelpView(
    BuildContext context,
    AppLocalizations l10n,
    bool isVi,
    List<_PaletteEntry> allEntries,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final pages =
        allEntries.where((e) => e.kind == _PaletteItemKind.page).toList();
    final settings =
        allEntries.where((e) => e.kind == _PaletteItemKind.setting).toList();
    final actions =
        allEntries.where((e) => e.kind == _PaletteItemKind.action).toList();

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              AlphaIcon(AlphaIcons.book, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isVi
                      ? 'Tra cứu nhanh tên trang, cài đặt & hành động'
                      : 'Quick Reference: Pages, Settings & Actions',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _showHelp = false),
                icon: const AlphaIcon(AlphaIcons.back, size: 16),
                label: Text(isVi ? 'Quay lại tìm' : 'Back'),
              ),
            ],
          ),
        ),
        _buildHelpSection(
          context: context,
          scheme: scheme,
          heading: isVi ? 'TRANG (PAGES)' : 'PAGES',
          items: pages,
        ),
        _buildHelpSection(
          context: context,
          scheme: scheme,
          heading: isVi ? 'CÀI ĐẶT NHANH (LIVE TOGGLES)' : 'QUICK SETTINGS',
          items: settings,
        ),
        _buildHelpSection(
          context: context,
          scheme: scheme,
          heading: isVi ? 'HÀNH ĐỘNG (ACTIONS)' : 'ACTIONS',
          items: actions,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            isVi ? 'PHÍM TẮT MẶC ĐỊNH / HIỆN TẠI' : 'ACTIVE KEYBOARD SHORTCUTS',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: scheme.primary,
              letterSpacing: 0.3,
            ),
          ),
        ),
        for (final def in KeyboardShortcutsService.definitions)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    def.localizedLabel(l10n),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                _buildShortcutChip(scheme, _shortcuts[def.id] ?? def.defaultKey),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            isVi
                ? 'Mẹo: Nhấn Esc để ưu tiên đóng trang/hộp thoại đang mở; chỉ đóng/mở thanh bên khi ở màn hình chat chính.'
                : 'Tip: Esc always closes the active page or dialog first, and toggles the sidebar only on the main chat screen.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ),
        ],
      ),
    );
  }

  Widget _buildEntryTile(
    BuildContext context,
    ColorScheme scheme,
    _PaletteEntry entry,
    bool selected,
  ) {
    final trailing = entry.trailingBuilder?.call(context) ??
        (entry.shortcut != null
            ? _buildShortcutChip(scheme, entry.shortcut!)
            : null);
    final stackChoiceRow =
        entry.trailingBuilder != null && entry.onInvoke == null;

    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.55)
          : Colors.transparent,
      child: InkWell(
        onTap: entry.onInvoke,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: stackChoiceRow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        AlphaIcon(
                          entry.icon,
                          size: 20,
                          color: selected
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                entry.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                entry.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(left: 32),
                      child: trailing,
                    ),
                  ],
                )
              : Row(
                  children: [
                    AlphaIcon(
                      entry.icon,
                      size: 20,
                      color:
                          selected ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            entry.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 10),
                      trailing,
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final scheme = Theme.of(context).colorScheme;
    final query = _queryController.text.trim();
    final allEntries = _buildEntries(l10n, isVi);
    final helpRequested =
        _showHelp || query == '?' || query.toLowerCase() == 'help';
    final filtered = query.isEmpty
        ? allEntries
        : allEntries.where((e) => _matches(e, query)).toList();

    final clampedIndex = filtered.isEmpty
        ? 0
        : _selectedIndex.clamp(0, filtered.length - 1);

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 560),
          child: Padding(
            padding: EdgeInsets.fromLTRB(14, 20, 14, 20 + bottomInset),
            child: Material(
              key: const ValueKey('command-palette-dialog'),
              color: scheme.surface,
              elevation: 18,
              shadowColor: Colors.black38,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: Focus(
                onKeyEvent: _handleKeyEvent,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Search header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                      child: Row(
                        children: [
                          AlphaIcon(
                            AlphaIcons.search,
                            color: scheme.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const ValueKey('command-palette-input'),
                              controller: _queryController,
                              focusNode: _focusNode,
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: isVi
                                    ? 'Tìm trang, hành động, cài đặt (VD: auto-recall, help)...'
                                    : 'Search pages, actions, settings (e.g. auto-recall, help)...',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('command-palette-help-btn'),
                            tooltip: isVi ? 'Trợ giúp (Help)' : 'Help',
                            isSelected: helpRequested,
                            onPressed: () {
                              setState(() {
                                if (helpRequested) {
                                  _showHelp = false;
                                  if (query == '?' ||
                                      query.toLowerCase() == 'help') {
                                    _queryController.clear();
                                  }
                                } else {
                                  _showHelp = true;
                                }
                              });
                            },
                            icon: const AlphaIcon(
                              AlphaIcons.help,
                            ),
                          ),
                          const SizedBox(width: 4),
                          _buildShortcutChip(scheme, 'Esc'),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Flexible(
                      child: _loading
                          ? const Padding(
                              padding: EdgeInsets.all(28),
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : helpRequested
                          ? _buildHelpView(context, l10n, isVi, allEntries)
                          : filtered.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AlphaIcon(
                                    AlphaIcons.searchOff,
                                    size: 36,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    isVi
                                        ? 'Không tìm thấy mục nào khớp "$query".'
                                        : 'No results matching "$query".',
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: () =>
                                        setState(() => _showHelp = true),
                                    icon: const AlphaIcon(
                                      AlphaIcons.help,
                                      size: 16,
                                    ),
                                    label: Text(
                                      isVi
                                          ? 'Mở Help để xem danh sách'
                                          : 'Open Help directory',
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              shrinkWrap: true,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              itemCount: filtered.length,
                              itemBuilder: (ctx, i) => _buildEntryTile(
                                ctx,
                                scheme,
                                filtered[i],
                                i == clampedIndex,
                              ),
                            ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              isVi
                                  ? '↑↓ chọn • Enter thực thi • Esc đóng • ? trợ giúp'
                                  : '↑↓ navigate • Enter run • Esc close • ? help',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildShortcutChip(
                            scheme,
                            _shortcuts['palette'] ?? 'Ctrl + K',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniChoiceRow<T> extends StatelessWidget {
  final T current;
  final List<(T, String)> items;
  final ValueChanged<T> onSelect;

  const _MiniChoiceRow({
    required this.current,
    required this.items,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.end,
      children: [
        for (final (value, label) in items)
          ChoiceChip(
            label: Text(label, style: const TextStyle(fontSize: 11)),
            selected: value == current,
            visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            selectedColor: scheme.primaryContainer,
            onSelected: (_) => onSelect(value),
          ),
      ],
    );
  }
}
