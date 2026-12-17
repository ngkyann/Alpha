import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../core/app_policies.dart';
import '../core/app_version.dart';
import '../core/locale_manager.dart';
import '../core/responsive.dart';
import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import '../models/memory_item.dart';
import '../services/api_key_pool_service.dart';
import '../services/atl_service.dart';
import '../services/conversation_json_service.dart';
import '../services/custom_shortcuts_service.dart';
import '../services/database_service.dart';
import '../services/keyboard_shortcuts_service.dart';
import '../services/memory_service.dart';
import '../services/model_discovery_service.dart';
import '../services/settings_service.dart';
import '../widgets/api_key_dialogs.dart';
import '../widgets/api_key_guide_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _service = SettingsService();
  final _poolService = ApiKeyPoolService();
  final _modelDiscovery = ModelDiscoveryService();
  final _atlService = AtlService();
  final _customShortcutsService = CustomShortcutsService();
  final _jsonService = ConversationJsonService();
  final _memoryService = MemoryService();
  final _dbService = DatabaseService();
  final _memoryController = TextEditingController();
  final ThemeManager _themeManager = ThemeManager();
  final LocaleManager _localeManager = LocaleManager();

  int _activeCategoryIndex = 0;

  bool _settingsChanged = false;
  bool _loading = true;
  String? _atlVersion;
  bool _isUpdatingAtl = false;
  Map<String, String> _shortcuts = {};
  List<PromptShortcut> _promptShortcuts = [];

  List<ApiKeyAccount> _accounts = [];
  List<MemoryItem> _memories = [];
  List<MemoryRelation> _relations = [];
  int _conversationCount = 0;
  RotationStrategy _rotationStrategy = RotationStrategy.smartFallback;
  KeyTierPreference _keyTierPreference = KeyTierPreference.autoBySensitivity;
  bool _conciseSystemPrompt = false;
  bool _autoRecallEnabled = true;
  bool _autoBranchEnabled = false;
  final Map<String, KeyValidationResult> _validationResults = {};
  final Set<String> _validatingKeyIds = {};

  @override
  void initState() {
    super.initState();
    _load();
    _loadAtlVersion();
  }

  Future<void> _load() async {
    final values = await Future.wait([
      _poolService.loadAccounts(),
      _poolService.loadRotationStrategy(),
      _poolService.loadKeyTierPreference(),
      _service.getConciseSystemPrompt(),
      _service.getAutoRecallEnabled(),
      _service.getKeyboardShortcuts(),
      _customShortcutsService.loadShortcuts(),
      _service.getAutoBranchEnabled(),
    ]);

    if (!mounted) return;
    setState(() {
      _accounts = values[0] as List<ApiKeyAccount>;
      _rotationStrategy = values[1] as RotationStrategy;
      _keyTierPreference = values[2] as KeyTierPreference;
      _conciseSystemPrompt = values[3] as bool;
      _autoRecallEnabled = values[4] as bool;
      _shortcuts = values[5] as Map<String, String>;
      _promptShortcuts = values[6] as List<PromptShortcut>;
      _autoBranchEnabled = values[7] as bool;
      _loading = false;
    });

    // Hydrate SQLite memories & conversation count asynchronously so initial
    // Settings paint is never delayed on native FFI isolate startup.
    await _loadDbData();
  }

  Future<void> _loadDbData() async {
    try {
      final memories = await _memoryService.loadMemories();
      final relations = await _memoryService.loadRelations();
      final convs = await _dbService.getConversations();
      if (!mounted) return;
      setState(() {
        _memories = memories;
        _relations = relations;
        _conversationCount = convs.length;
      });
    } catch (_) {
      // Keep graceful defaults if SQLite is uninitialized in isolated widget tests.
    }
  }

  Future<void> _reloadMemoryState() async {
    try {
      final memories = await _memoryService.loadMemories();
      final relations = await _memoryService.loadRelations();
      if (!mounted) return;
      setState(() {
        _memories = memories;
        _relations = relations;
        _settingsChanged = true;
      });
    } catch (_) {}
  }

  Future<void> _addMemoryEntry() async {
    final text = _memoryController.text.trim();
    if (text.isEmpty) return;
    try {
      await _memoryService.saveMemory(content: text, category: 'manual');
      _memoryController.clear();
      await _reloadMemoryState();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  void _selectCategory(int index) {
    if (_activeCategoryIndex == index) return;
    setState(() => _activeCategoryIndex = index);
  }

  Future<void> _loadAtlVersion() async {
    final atl = await _atlService.getLocalAtl();
    if (mounted) {
      setState(() => _atlVersion = atl['version']);
    }
  }

  Future<void> _saveAccounts(List<ApiKeyAccount> updated) async {
    final normalized = ApiKeyPoolService.enforceTwoSlotConstraints(updated);
    await _poolService.saveAccounts(normalized);
    if (!mounted) return;
    final reloaded = await _poolService.loadAccounts();
    if (!mounted) return;
    setState(() {
      _accounts = reloaded;
      _settingsChanged = true;
    });
  }

  Future<void> _addOrEditKey({
    ApiKeyAccount? existing,
    String? initialProviderId,
    KeyTierSlot initialSlot = KeyTierSlot.general,
  }) async {
    final result = await showApiKeyEditorDialog(
      context,
      existing: existing,
      initialProviderId: initialProviderId,
      initialSlot: initialSlot,
      existingAccounts: _accounts,
      nextPriority: _accounts.length,
    );
    if (result == null || !mounted) return;

    final updated = List<ApiKeyAccount>.from(_accounts);
    if (existing == null) {
      updated.add(result);
    } else {
      final index = updated.indexWhere((a) => a.id == existing.id);
      if (index >= 0) {
        updated[index] = result;
      } else {
        updated.add(result);
      }
      _validationResults.remove(existing.id);
    }
    await _saveAccounts(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).apiKeySaved)),
    );
  }

  Future<void> _batchImportKeys() async {
    final imported = await showBatchImportKeysDialog(
      context,
      existingAccounts: _accounts,
    );
    if (imported == null || imported.isEmpty || !mounted) return;

    final updated = [..._accounts, ...imported];
    await _saveAccounts(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).apiKeySaved)),
    );
  }

  Future<void> _toggleAccount(ApiKeyAccount account, bool enabled) async {
    final updated = _accounts
        .map((a) => a.id == account.id ? a.copyWith(enabled: enabled) : a)
        .toList();
    await _saveAccounts(updated);
  }

  Future<void> _moveAccount(int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= _accounts.length) return;
    final updated = List<ApiKeyAccount>.from(_accounts);
    final item = updated.removeAt(index);
    updated.insert(target, item);
    await _saveAccounts(updated);
  }

  Future<void> _deleteAccount(ApiKeyAccount account) async {
    final hadPaid = _accounts.any(
      (a) =>
          a.id != account.id &&
          a.providerId == account.providerId &&
          a.tierSlot == KeyTierSlot.paidOnly,
    );
    final remainingGeneral = _accounts.any(
      (a) =>
          a.id != account.id &&
          a.providerId == account.providerId &&
          a.tierSlot == KeyTierSlot.general,
    );
    final updated = _accounts.where((a) => a.id != account.id).toList();
    _validationResults.remove(account.id);
    await _saveAccounts(updated);
    if (hadPaid && !remainingGeneral && mounted) {
      final isVi = Localizations.localeOf(context).languageCode == 'vi';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã tự động chuyển 1 key Ngăn 2 sang Ngăn 1 vì Ngăn 1 bắt buộc phải có.'
                : 'Promoted a Slot 2 key to Slot 1 because Slot 1 is required first.',
          ),
        ),
      );
    }
  }

  Future<void> _validateKey(ApiKeyAccount account) async {
    if (_validatingKeyIds.contains(account.id)) return;
    setState(() => _validatingKeyIds.add(account.id));
    try {
      final res = await _modelDiscovery.validateAccountZeroToken(account);
      if (!mounted) return;
      setState(() {
        _validationResults[account.id] = res;
      });
    } finally {
      if (mounted) setState(() => _validatingKeyIds.remove(account.id));
    }
  }

  Future<void> _manualUpdateAtl() async {
    final l10n = AppLocalizations.of(context);
    if (_isUpdatingAtl) return;
    setState(() => _isUpdatingAtl = true);
    try {
      final hasUpdate = await _atlService.checkAndDownload(
        onStatus: (status) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(status),
              duration: const Duration(seconds: 1),
            ),
          );
        },
      );
      if (!mounted) return;
      await _loadAtlVersion();
      if (!mounted) return;
      if (!hasUpdate) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.atlUpdateNone)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.atlUpdateFailed(e))));
      }
    } finally {
      if (mounted) setState(() => _isUpdatingAtl = false);
    }
  }

  Future<void> _selectTheme(AppThemeMode mode) => _themeManager.setTheme(mode);

  String _themeName(AppLocalizations l10n, AppThemeMode mode) => switch (mode) {
    AppThemeMode.system => l10n.systemMode,
    AppThemeMode.light => l10n.lightMode,
    AppThemeMode.dark => l10n.darkMode,
    AppThemeMode.gray => l10n.grayMode,
  };

  AppColorPalette _paletteFor(
    AppThemeMode mode,
    Brightness platformBrightness,
  ) => switch (mode) {
    AppThemeMode.system =>
      platformBrightness == Brightness.light ? AppColors.light : AppColors.dark,
    AppThemeMode.light => AppColors.light,
    AppThemeMode.dark => AppColors.dark,
    AppThemeMode.gray => AppColors.gray,
  };

  Future<void> _editShortcut(ShortcutDefinition definition) async {
    final l10n = AppLocalizations.of(context);
    if (!definition.editable) return;
    final value = await showDialog<String>(
      context: context,
      builder: (_) =>
          _ShortcutCaptureDialog(title: definition.localizedLabel(l10n)),
    );
    if (value == null || !mounted) return;
    if (!KeyboardShortcutsService.isValidCombination(value)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.invalidShortcut)));
      return;
    }
    final duplicate = _shortcuts.entries.any(
      (entry) =>
          entry.key != definition.id &&
          entry.value.toLowerCase() == value.toLowerCase(),
    );
    if (duplicate) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.duplicateShortcut)));
      return;
    }
    final updated = Map<String, String>.from(_shortcuts)
      ..[definition.id] = value;
    await _service.saveKeyboardShortcuts(updated);
    if (mounted) {
      setState(() {
        _shortcuts = updated;
        _settingsChanged = true;
      });
    }
  }

  Widget _sectionHeader(String title, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        ?trailing,
      ],
    ),
  );

  Widget _surface({required Widget child}) =>
      Card(margin: EdgeInsets.zero, child: child);

  Widget _buildAppearance(AppThemeMode activeMode) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);

    return _surface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.theme,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 460 ? 2 : 4;
                final spacing = 10.0;
                final itemWidth =
                    (constraints.maxWidth - spacing * (columns - 1)) / columns;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: AppThemeMode.values.map((mode) {
                    final palette = _paletteFor(mode, platformBrightness);
                    final selected = mode == activeMode;
                    final isSystem = mode == AppThemeMode.system;

                    return SizedBox(
                      width: itemWidth,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _selectTheme(mode),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: palette.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? colors.primary
                                  : palette.outline,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (isSystem)
                                    Icon(
                                      Icons.brightness_auto_rounded,
                                      size: 16,
                                      color: palette.primary,
                                    )
                                  else ...[
                                    Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: palette.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: palette.surface,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: palette.outline,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const Spacer(),
                                  if (selected)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: colors.primary,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _themeName(l10n, mode),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.foreground,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const Divider(height: 24),
            ValueListenableBuilder<double>(
              valueListenable: _themeManager.fontScale,
              builder: (context, scale, _) {
                final bucket = scale < 0.95
                    ? 0.9
                    : scale > 1.05
                    ? 1.12
                    : 1.0;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isVi ? 'Cỡ chữ hiển thị' : 'Text Size',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<double>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: 0.9,
                          label: Text(isVi ? 'Nhỏ' : 'Small'),
                        ),
                        ButtonSegment(
                          value: 1.0,
                          label: Text(isVi ? 'Tiêu chuẩn' : 'Standard'),
                        ),
                        ButtonSegment(
                          value: 1.12,
                          label: Text(isVi ? 'Lớn' : 'Large'),
                        ),
                      ],
                      selected: {bucket},
                      onSelectionChanged: (sel) {
                        _themeManager.setFontScale(sel.first);
                        setState(() => _settingsChanged = true);
                      },
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        isVi
                            ? 'Xem trước: Cỡ chữ này được áp dụng cho tin nhắn và toàn bộ ứng dụng.'
                            : 'Preview: This text scale applies across messages and menus.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13.5 * bucket,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiKeySection() {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColors = theme.extension<AppStatusColors>();
    final enabledCount = _accounts.where((a) => a.enabled).length;

    // Group accounts cleanly by providerId in priority appearance order.
    final providerOrder = <String>[];
    final byProvider = <String, List<ApiKeyAccount>>{};
    for (final a in _accounts) {
      if (!byProvider.containsKey(a.providerId)) {
        providerOrder.add(a.providerId);
        byProvider[a.providerId] = [];
      }
      byProvider[a.providerId]!.add(a);
    }

    return _surface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    l10n.activeKeysSummary(enabledCount, _accounts.length),
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _batchImportKeys,
                      icon: const Icon(Icons.playlist_add_rounded, size: 18),
                      label: Text(l10n.batchImportKeys),
                    ),
                    FilledButton.icon(
                      onPressed: () => _addOrEditKey(),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l10n.addApiKey),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.primaryContainer.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                isVi
                    ? 'Mỗi nhà cung cấp gồm 2 ngăn: ngăn 1 nhận mọi loại key và phải có trước; ngăn 2 chỉ dành cho key trả phí để bảo vệ thông tin riêng tư.'
                    : 'Each provider uses 2 slots: Slot 1 is required first and accepts any key; Slot 2 is reserved for Paid keys on private prompts.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 12),
            if (_accounts.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.vpn_key_outlined,
                      size: 32,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.noApiKeysConfigured,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.noApiKeysSubtitle,
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              for (final pid in providerOrder) ...[
                _buildProviderSlotGroupCard(
                  pid,
                  byProvider[pid]!,
                  statusColors,
                ),
                const SizedBox(height: 10),
              ],
            _buildMissingProviderGuides(),
          ],
        ),
      ),
    );
  }

  Widget _buildProviderSlotGroupCard(
    String providerId,
    List<ApiKeyAccount> items,
    AppStatusColors? statusColors,
  ) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final preset = ProviderRegistry.byId(providerId);
    final slot1Items = items.where((a) => a.isGeneralSlot).toList();
    final slot2Items = items.where((a) => a.isPaidSlot).toList();
    final hasSlot1 = ApiKeyPoolService.hasGeneralSlotKey(_accounts, providerId);

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  preset.displayName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isVi
                      ? 'Ngăn 1: ${slot1Items.length} • Paid: ${slot2Items.length}'
                      : 'Slot 1: ${slot1Items.length} • Paid: ${slot2Items.length}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
            ],
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isVi ? 'Ngăn 1 • chung' : 'Slot 1 • General',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _addOrEditKey(
                    initialProviderId: providerId,
                    initialSlot: KeyTierSlot.general,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: Text(isVi ? 'Ngăn 1' : 'Slot 1'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final acc in slot1Items) ...[
              _buildKeyCard(acc, _accounts.indexOf(acc), statusColors),
              const SizedBox(height: 8),
            ],
            const Divider(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isVi ? 'Ngăn 2 • chỉ Paid' : 'Slot 2 • Paid Only',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: hasSlot1 ? colors.secondary : colors.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: hasSlot1
                      ? () => _addOrEditKey(
                          initialProviderId: providerId,
                          initialSlot: KeyTierSlot.paidOnly,
                        )
                      : () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isVi
                                    ? 'Ngăn 1 bắt buộc có key trước khi thêm key vào ngăn 2.'
                                    : 'Slot 1 requires a key first before adding a Slot 2 key.',
                              ),
                            ),
                          );
                        },
                  icon: Icon(
                    hasSlot1 ? Icons.verified_user_outlined : Icons.lock_outline,
                    size: 15,
                  ),
                  label: Text(isVi ? 'Ngăn 2' : 'Slot 2'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            if (slot2Items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  isVi
                      ? 'Chưa có key PAID riêng. Chỉ nhập key trả phí vào ngăn này.'
                      : 'No dedicated PAID keys yet. Place only paid keys in this slot.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else
              for (final acc in slot2Items) ...[
                const SizedBox(height: 6),
                _buildKeyCard(acc, _accounts.indexOf(acc), statusColors),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildAiAndOrchestratorSection() {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColors = theme.extension<AppStatusColors>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _surface(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _autoRecallEnabled,
                  title: const Text('Auto-Recall'),
                  subtitle: Text(
                    isVi
                        ? 'Tự động nạp bộ nhớ ngữ cảnh khi gửi hoặc gọi lại prompt.'
                        : 'Automatically attach relevant conversation memory when sending or recalling prompts.',
                    style: theme.textTheme.bodySmall,
                  ),
                  onChanged: (value) async {
                    await _service.saveAutoRecallEnabled(value);
                    if (!mounted) return;
                    setState(() {
                      _autoRecallEnabled = value;
                      _settingsChanged = true;
                    });
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _autoBranchEnabled,
                  title: const Text('Auto-Branch'),
                  subtitle: Text(
                    isVi
                        ? 'Tạo nhánh phiên bản mới khi sửa hoặc gọi lại prompt thay vì xóa nội dung cũ.'
                        : 'Create a new sibling branch when editing or recalling prompts instead of overwriting history.',
                    style: theme.textTheme.bodySmall,
                  ),
                  onChanged: (value) async {
                    await _service.saveAutoBranchEnabled(value);
                    if (!mounted) return;
                    setState(() {
                      _autoBranchEnabled = value;
                      _settingsChanged = true;
                    });
                  },
                ),
                const SizedBox(height: 6),
                Text(
                  isVi ? 'Chế độ phối hợp nhánh & Recall' : 'Branch & Recall Mode',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(
                        isVi ? 'Recall trực tiếp' : 'Direct Recall',
                      ),
                      selected: !_autoBranchEnabled && _autoRecallEnabled,
                      onSelected: (_) async {
                        await _service.saveAutoBranchEnabled(false);
                        await _service.saveAutoRecallEnabled(true);
                        if (!mounted) return;
                        setState(() {
                          _autoBranchEnabled = false;
                          _autoRecallEnabled = true;
                          _settingsChanged = true;
                        });
                      },
                    ),
                    ChoiceChip(
                      label: Text(
                        isVi ? 'Tạo nhánh phiên bản' : 'Version Branching',
                      ),
                      selected: _autoBranchEnabled && !_autoRecallEnabled,
                      onSelected: (_) async {
                        await _service.saveAutoBranchEnabled(true);
                        await _service.saveAutoRecallEnabled(false);
                        if (!mounted) return;
                        setState(() {
                          _autoBranchEnabled = true;
                          _autoRecallEnabled = false;
                          _settingsChanged = true;
                        });
                      },
                    ),
                    ChoiceChip(
                      label: const Text('A/B Testing'),
                      selected: _autoBranchEnabled && _autoRecallEnabled,
                      onSelected: (_) async {
                        await _service.saveAutoBranchEnabled(true);
                        await _service.saveAutoRecallEnabled(true);
                        if (!mounted) return;
                        setState(() {
                          _autoBranchEnabled = true;
                          _autoRecallEnabled = true;
                          _settingsChanged = true;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  switch ((_autoBranchEnabled, _autoRecallEnabled)) {
                    (false, true) => isVi
                        ? 'Tắt nhánh tự động, bật Recall: giữ hành vi cập nhật trực tiếp trên hội thoại hiện tại và nạp bộ nhớ liên quan.'
                        : 'Branch off, Recall on: updates the current thread in place while injecting relevant recalled memory.',
                    (true, false) => isVi
                        ? 'Bật nhánh tự động, tắt Recall: giữ nguyên câu trả lời cũ và tạo nhánh phiên bản mới cho mỗi lần sửa hoặc gọi lại prompt.'
                        : 'Branch on, Recall off: preserves prior responses intact and forks a new sibling branch for each prompt revision.',
                    (true, true) => isVi
                        ? 'A/B Testing: vừa tách nhánh giữ nguyên phiên bản cũ, vừa nạp Auto-Recall để so sánh chất lượng giữa các nhánh.'
                        : 'A/B Testing: preserves prior versions on sibling branches while attaching Auto-Recall context for side-by-side comparison.',
                    (false, false) => isVi
                        ? 'Đều đang tắt: chạy thẳng prompt mới trên hội thoại hiện tại mà không chèn ký ức tự động.'
                        : 'Both off: runs prompts directly on the active thread without auto-recalled memory or automatic branching.',
                  },
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.hub_outlined,
                            size: 16,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isVi
                                  ? 'Cơ chế Auto-Recall & Auto-Branch'
                                  : 'How Auto-Recall & Auto-Branch Work',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isVi
                            ? '1. Ghi nhớ & Recall: Trích xuất thông tin bền vững từ cuộc trò chuyện và tự nạp ngữ cảnh liên quan cùng bản tóm tắt đã nén.\n'
                                  '2. Auto-Branch: Khi bật, mỗi lần sửa hoặc gọi lại prompt cũ sẽ tách thành Nhánh 1, Nhánh 2 để giữ nguyên lịch sử trước đó.\n'
                                  '3. Trích nhánh thủ công vẫn luôn dùng được ngay trên từng tin nhắn để rẽ nhánh từ mọi đoạn bất kỳ.'
                            : '1. Capture & Recall: Extracts persistent facts from conversations and hydrates relevant memory plus compressed summaries.\n'
                                  '2. Auto-Branch: When enabled, editing or recalling a prompt creates sibling branches without erasing previous answers.\n'
                                  '3. Manual branch extraction remains available directly on every message bubble.',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 20),
                Text(
                  isVi ? 'Điều phối 2 ngăn key' : 'Key Tier Routing',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                SegmentedButton<KeyTierPreference>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: KeyTierPreference.autoBySensitivity,
                      label: Text(isVi ? 'AI tự chọn' : 'Auto'),
                    ),
                    ButtonSegment(
                      value: KeyTierPreference.preferGeneralFree,
                      label: Text(isVi ? 'Ngăn 1' : 'Slot 1'),
                    ),
                    ButtonSegment(
                      value: KeyTierPreference.preferPaid,
                      label: Text(isVi ? 'Ngăn 2' : 'Slot 2'),
                    ),
                  ],
                  selected: {_keyTierPreference},
                  onSelectionChanged: (selection) async {
                    final next = selection.first;
                    await _poolService.saveKeyTierPreference(next);
                    if (!mounted) return;
                    setState(() {
                      _keyTierPreference = next;
                      _settingsChanged = true;
                    });
                  },
                ),
                const SizedBox(height: 6),
                Text(switch (_keyTierPreference) {
                  KeyTierPreference.autoBySensitivity =>
                    isVi
                        ? 'Prompt thông thường dùng ngăn 1; prompt có thông tin cá nhân ưu tiên ngăn 2.'
                        : 'Standard prompts use Slot 1; sensitive prompts prioritize Slot 2.',
                  KeyTierPreference.preferGeneralFree =>
                    isVi
                        ? 'Luôn ưu tiên ngăn 1 trước cho mọi prompt.'
                        : 'Always prefer Slot 1 first across all prompts.',
                  KeyTierPreference.preferPaid =>
                    isVi
                        ? 'Luôn ưu tiên ngăn 2 trước nếu nhà cung cấp có key trả phí.'
                        : 'Always prioritize Slot 2 keys when available.',
                }, style: theme.textTheme.bodySmall),
                const Divider(height: 20),
                Text(l10n.rotationStrategy, style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                SegmentedButton<RotationStrategy>(
                  segments: [
                    ButtonSegment(
                      value: RotationStrategy.smartFallback,
                      label: Text(l10n.strategySmartFallback),
                    ),
                    ButtonSegment(
                      value: RotationStrategy.roundRobin,
                      label: Text(l10n.strategyRoundRobin),
                    ),
                    ButtonSegment(
                      value: RotationStrategy.priorityOrder,
                      label: Text(l10n.strategyPriorityOrder),
                    ),
                  ],
                  selected: {_rotationStrategy},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) async {
                    final next = selection.first;
                    await _poolService.saveRotationStrategy(next);
                    if (!mounted) return;
                    setState(() {
                      _rotationStrategy = next;
                      _settingsChanged = true;
                    });
                  },
                ),
                const SizedBox(height: 6),
                Text(switch (_rotationStrategy) {
                  RotationStrategy.smartFallback => l10n.strategySmartFallbackDesc,
                  RotationStrategy.roundRobin => l10n.strategyRoundRobinDesc,
                  RotationStrategy.priorityOrder => l10n.strategyPriorityOrderDesc,
                }, style: theme.textTheme.bodySmall),
                const Divider(height: 20),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _conciseSystemPrompt,
                  title: Text(l10n.conciseSystemPrompt),
                  subtitle: Text(
                    l10n.conciseSystemPromptDesc,
                    style: theme.textTheme.bodySmall,
                  ),
                  onChanged: (value) async {
                    await _service.saveConciseSystemPrompt(value);
                    if (!mounted) return;
                    setState(() {
                      _conciseSystemPrompt = value;
                      _settingsChanged = true;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _surface(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.psychology_alt_outlined,
                      size: 19,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isVi
                            ? 'Bộ nhớ AI (${_memories.length})'
                            : 'AI Memory (${_memories.length})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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
                        isVi ? 'Liên kết: ${_relations.length}' : 'Graph: ${_relations.length}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColors?.info ?? colors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  isVi
                      ? 'Thêm các ghi nhớ dài hạn để AI tự động áp dụng xuyên suốt mọi cuộc trò chuyện.'
                      : 'Store persistent facts so AI applies your preferences across conversations.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _memoryController,
                        onSubmitted: (_) => _addMemoryEntry(),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: isVi
                              ? 'VD: Tôi lập trình Flutter và thích code gọn, tối giản...'
                              : 'e.g. I write Flutter and prefer concise answers...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _addMemoryEntry,
                      child: Text(isVi ? 'Lưu' : 'Save'),
                    ),
                  ],
                ),
                if (_relations.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    isVi
                        ? 'Đồ thị liên kết thực thể'
                        : 'Context Entity Graph',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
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
                              await _reloadMemoryState();
                            },
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 12),
                if (_memories.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isVi
                          ? 'Chưa có ký ức nào được lưu. Bạn có thể nhập ở ô phía trên hoặc nhắn "nhớ rằng..." trong lúc trò chuyện.'
                          : 'No saved memories yet. Add one above or say "remember that..." during chat.',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                else
                  for (var i = 0; i < _memories.length; i++) ...[
                    Container(
                      margin: EdgeInsets.only(
                        bottom: i < _memories.length - 1 ? 8 : 0,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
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
                                const SizedBox(height: 2),
                                Text(
                                  _memories[i].category,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.delete,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: colors.error,
                            ),
                            onPressed: () async {
                              await _memoryService.deleteMemory(_memories[i].id);
                              await _reloadMemoryState();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Shows quick-get guides as a clean vertical list for providers without an API key yet.
  Widget _buildMissingProviderGuides() {
    final configuredIds = _accounts
        .where((a) => a.hasValidConfiguration)
        .map((a) => a.providerId)
        .toSet();
    final missingPresets = ProviderRegistry.presets
        .where(
          (p) =>
              p.hasOnlinePortal &&
              p.requiresApiKey &&
              !configuredIds.contains(p.id),
        )
        .toList(growable: false);

    if (missingPresets.isEmpty) return const SizedBox.shrink();

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColors = theme.extension<AppStatusColors>();

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.explore_outlined, size: 17, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isVi
                        ? 'Chưa có API key? Danh sách nhà cung cấp'
                        : 'Need an API Key? Available Providers',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < missingPresets.length; i++) ...[
              Builder(
                builder: (context) {
                  final preset = missingPresets[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          preset.hasFreeTier
                              ? Icons.card_giftcard_rounded
                              : Icons.vpn_key_outlined,
                          size: 17,
                          color: preset.hasFreeTier
                              ? (statusColors?.success ?? colors.primary)
                              : colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  preset.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (preset.hasFreeTier) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (statusColors?.success ??
                                            colors.primary)
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isVi ? 'Miễn phí' : 'Free',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: statusColors?.success ??
                                          colors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => showProviderQuickGuideDialog(
                            context,
                            preset,
                            onAddKeyNow: () =>
                                _addOrEditKey(initialProviderId: preset.id),
                          ),
                          child: Text(isVi ? 'Hướng dẫn' : 'Guide'),
                        ),
                        const SizedBox(width: 4),
                        FilledButton.tonal(
                          onPressed: () =>
                              _addOrEditKey(initialProviderId: preset.id),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          child: Text(isVi ? 'Thêm' : 'Add'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              if (i < missingPresets.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKeyCard(
    ApiKeyAccount account,
    int index,
    AppStatusColors? statusColors,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final validation = _validationResults[account.id];
    final validating = _validatingKeyIds.contains(account.id);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(
          alpha: account.enabled ? 0.65 : 0.3,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: validation != null && !validation.ok
              ? colors.error.withValues(alpha: 0.7)
              : colors.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: colors.primary.withValues(alpha: 0.14),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${account.preset.displayName} • ${account.maskedKey}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    if (account.baseUrlOverride != null &&
                        account.baseUrlOverride!.isNotEmpty)
                      Text(
                        account.effectiveBaseUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              Switch(
                value: account.enabled,
                onChanged: (value) => _toggleAccount(account, value),
              ),
            ],
          ),
          if (validation != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: (validation.ok
                        ? (statusColors?.success ?? colors.primary)
                        : colors.error)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                validation.ok
                    ? l10n.keyValidModelsFound(validation.chatModelCount)
                    : l10n.keyValidationFailed(validation.errorMessage ?? ''),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: validation.ok
                      ? (statusColors?.success ?? colors.primary)
                      : colors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 2,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: validating ? null : () => _validateKey(account),
                icon: validating
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.verified_outlined, size: 16),
                label: Text(l10n.validateKey),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.moveUp,
                    onPressed: index > 0 ? () => _moveAccount(index, -1) : null,
                    icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: l10n.moveDown,
                    onPressed: index < _accounts.length - 1
                        ? () => _moveAccount(index, 1)
                        : null,
                    icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: l10n.editKey,
                    onPressed: () => _addOrEditKey(existing: account),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: l10n.deleteKey,
                    onPressed: () => _deleteAccount(account),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: colors.error,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showAlphaLogo() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GestureDetector(
          onTap: () => Navigator.of(dialogContext).pop(),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 360),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(dialogContext).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Image.asset(
              'assets/images/alpha_logo.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.broken_image_outlined, size: 72),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSystemInfo() {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _surface(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 19,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isVi
                            ? 'Bản quyền & trạng thái mã nguồn'
                            : 'License & Source Status',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Closed-Source',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isVi
                      ? 'Alpha hiện là phần mềm mã nguồn đóng và chưa có kế hoạch mở mã nguồn trong tương lai gần. Toàn bộ API key, lịch sử trò chuyện, bộ nhớ AI và bảng thống kê P/P được lưu cục bộ 100% trên thiết bị.'
                      : 'Alpha is proprietary closed-source software with no plans to open-source in the foreseeable future. All API keys, chat logs, AI memories, and telemetry reside 100% locally on your device.',
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _surface(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.rule_outlined),
                title: Text(l10n.atlVersion),
                subtitle: Text(_atlVersion ?? l10n.atlNeverLoaded),
                trailing: _isUpdatingAtl
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        tooltip: l10n.updateAtl,
                        onPressed: _manualUpdateAtl,
                        icon: const Icon(Icons.download_rounded),
                      ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('Alpha'),
                subtitle: Text(l10n.alphaAiAssistant),
                trailing: const Icon(Icons.open_in_full_rounded, size: 18),
                onTap: _showAlphaLogo,
              ),
              ListTile(
                leading: const Icon(Icons.tag),
                title: Text(l10n.appVersion),
                subtitle: Text(AppVersion.display),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              for (final doc in AppPolicyDocument.values)
                ListTile(
                  leading: Icon(switch (doc) {
                    AppPolicyDocument.privacy => Icons.privacy_tip_outlined,
                    AppPolicyDocument.terms => Icons.gavel_outlined,
                    AppPolicyDocument.security => Icons.shield_outlined,
                  }),
                  title: Text(AppPolicies.title(doc, isVi: isVi)),
                  subtitle: Text(
                    AppPolicies.summary(doc, isVi: isVi),
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => AppPolicies.showPolicyDialog(context, doc),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildShortcuts() {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final definitions = KeyboardShortcutsService.definitions;
    final scheme = Theme.of(context).colorScheme;
    final isCompact = AppBreakpoints.isCompact(context);

    final promptShortcutCard = _surface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isVi ? 'Lệnh tắt prompt' : 'Prompt Shortcuts',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => _showPromptShortcutEditor(),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: Text(isVi ? 'Thêm' : 'Add'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isVi
                  ? 'Gõ /lệnh hoặc chạm chip trên thanh chat để chèn nhanh mẫu prompt.'
                  : 'Type /command or tap a composer chip to run custom templates.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < _promptShortcuts.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _promptShortcuts[i].trigger,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            CustomShortcutsService.displayTitle(
                              _promptShortcuts[i],
                              isVi: isVi,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Switch(
                          value: _promptShortcuts[i].enabled,
                          onChanged: (enabled) async {
                            final list = List<PromptShortcut>.from(
                              _promptShortcuts,
                            );
                            list[i] = list[i].copyWith(enabled: enabled);
                            await _customShortcutsService.saveShortcuts(list);
                            if (!mounted) return;
                            setState(() {
                              _promptShortcuts = list;
                              _settingsChanged = true;
                            });
                          },
                        ),
                        IconButton(
                          tooltip: l10n.edit,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _showPromptShortcutEditor(
                            existing: _promptShortcuts[i],
                          ),
                        ),
                        if (!_promptShortcuts[i].isBuiltIn)
                          IconButton(
                            tooltip: l10n.delete,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: scheme.error,
                            ),
                            onPressed: () async {
                              final updated = await _customShortcutsService
                                  .deleteShortcut(_promptShortcuts[i].id);
                              if (!mounted) return;
                              setState(() {
                                _promptShortcuts = updated;
                                _settingsChanged = true;
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CustomShortcutsService.displayTemplate(
                        _promptShortcuts[i],
                        isVi: isVi,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (i < _promptShortcuts.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    );

    final listContent = Column(
      children: [
        for (var i = 0; i < definitions.length; i++) ...[
          ListTile(
            dense: true,
            title: Text(definitions[i].localizedLabel(l10n)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: .25),
                    ),
                  ),
                  child: Text(
                    _shortcuts[definitions[i].id] ?? definitions[i].defaultKey,
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                      fontFamilyFallback: AppColors.monoFontFallback,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: definitions[i].editable
                      ? l10n.editShortcut
                      : l10n.fixedShortcut,
                  onPressed: definitions[i].editable
                      ? () => _editShortcut(definitions[i])
                      : null,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
              ],
            ),
          ),
          if (i < definitions.length - 1) const Divider(height: 1),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        promptShortcutCard,
        const SizedBox(height: 12),
        if (isCompact)
          _surface(
            child: ExpansionTile(
              leading: const Icon(Icons.keyboard_alt_outlined),
              title: Text(l10n.keyboardShortcuts),
              children: [listContent],
            ),
          )
        else
          _surface(child: listContent),
      ],
    );
  }

  Future<void> _showPromptShortcutEditor({PromptShortcut? existing}) async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final triggerCtrl = TextEditingController(text: existing?.trigger ?? '/');
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final tplCtrl = TextEditingController(
      text: existing?.template ?? '{{input}}',
    );
    var pinnedToBar = existing?.pinnedToBar ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(
            existing == null
                ? (isVi ? 'Thêm lệnh tắt prompt' : 'Add Prompt Shortcut')
                : (isVi ? 'Sửa lệnh tắt prompt' : 'Edit Prompt Shortcut'),
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: triggerCtrl,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Lệnh tắt (/...)' : 'Trigger (/cmd)',
                      hintText: '/review',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Tên ngắn trên nút' : 'Chip Title',
                      hintText: isVi ? 'Sửa code' : 'Review Code',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: tplCtrl,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: isVi
                          ? 'Mẫu prompt (dùng {{input}} cho phần nhập thêm)'
                          : 'Template (use {{input}} placeholder)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: pinnedToBar,
                    title: Text(
                      isVi
                          ? 'Ghim lên thanh chạm nhanh'
                          : 'Pin to Composer Quick Bar',
                    ),
                    onChanged: (v) => setDialogState(() => pinnedToBar = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () async {
                if (triggerCtrl.text.trim().isEmpty ||
                    tplCtrl.text.trim().isEmpty) {
                  return;
                }
                final updated = await _customShortcutsService.upsertShortcut(
                  id: existing?.id,
                  trigger: triggerCtrl.text,
                  title: titleCtrl.text,
                  template: tplCtrl.text,
                  pinnedToBar: pinnedToBar,
                );
                if (mounted) {
                  setState(() {
                    _promptShortcuts = updated;
                    _settingsChanged = true;
                  });
                }
                if (dialogCtx.mounted) Navigator.pop(dialogCtx, true);
              },
              child: Text(AppLocalizations.of(context).save),
            ),
          ],
        ),
      ),
    );
    triggerCtrl.dispose();
    titleCtrl.dispose();
    tplCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi ? 'Đã lưu lệnh tắt prompt!' : 'Prompt shortcut saved!',
          ),
        ),
      );
    }
  }

  Widget _buildJsonDataSection() {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    return _surface(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.storage_outlined),
            title: Text(
              isVi ? 'Dữ liệu cục bộ trên thiết bị' : 'Local Device Storage',
            ),
            subtitle: Text(
              isVi
                  ? '$_conversationCount hội thoại · ${_accounts.length} API key · ${_memories.length} ký ức'
                  : '$_conversationCount conversations · ${_accounts.length} API keys · ${_memories.length} memories',
              style: theme.textTheme.bodySmall,
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: Text(
              isVi
                  ? 'Xuất toàn bộ hội thoại ra JSON'
                  : 'Export All Conversations',
            ),
            subtitle: Text(
              isVi
                  ? 'Sao lưu toàn bộ tin nhắn, nhánh hội thoại và ngữ cảnh đã nén.'
                  : 'Backup messages, branches, and compressed summaries cleanly.',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () async {
              try {
                final raw = await _jsonService.exportAllJson();
                await _jsonService.saveExportFile(
                  jsonContent: raw,
                  fileName: 'alpha_conversations_backup.json',
                  dialogTitle: isVi
                      ? 'Xuất toàn bộ hội thoại JSON'
                      : 'Export Conversations JSON',
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Export failed: $e')),
                );
              }
            },
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.file_upload_outlined),
            title: Text(
              isVi
                  ? 'Nhập hội thoại từ file JSON'
                  : 'Import Conversations from JSON',
            ),
            subtitle: Text(
              isVi
                  ? 'Hỗ trợ file .json xuất từ Alpha trên Android, iOS, Web và máy tính.'
                  : 'Supports Alpha JSON files across Android, iOS, Web & Desktop.',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () async {
              try {
                final res = await _jsonService.pickAndImportJsonFile();
                if (res == null || !mounted) return;
                setState(() => _settingsChanged = true);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isVi
                          ? 'Đã nhập ${res.importedCount} cuộc hội thoại!'
                          : 'Imported ${res.importedCount} conversation(s)!',
                    ),
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Import failed: $e')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLanguage(Locale locale) {
    final l10n = AppLocalizations.of(context);
    String languageName(String code) =>
        code == 'vi' ? l10n.vietnamese : l10n.english;

    return _surface(
      child: PopupMenuButton<Locale>(
        tooltip: l10n.language,
        onSelected: (value) async {
          await _localeManager.setLocale(value);
          if (!mounted) return;
          setState(() => _settingsChanged = true);
        },
        itemBuilder: (_) => AppLocalizations.supportedLocales
            .map(
              (item) => PopupMenuItem<Locale>(
                value: item,
                child: Row(
                  children: [
                    Expanded(child: Text(languageName(item.languageCode))),
                    if (item.languageCode == locale.languageCode)
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                  ],
                ),
              ),
            )
            .toList(),
        child: ListTile(
          leading: const Icon(Icons.language_rounded),
          title: Text(l10n.language),
          subtitle: Text(languageName(locale.languageCode)),
          trailing: const Icon(Icons.expand_more_rounded),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _memoryController.dispose();
    _atlService.dispose();
    super.dispose();
  }

  Widget _buildActiveCategorySection(
    int index,
    AppThemeMode mode,
    AppLocalizations l10n,
    bool isVi,
  ) {
    return switch (index) {
      0 => Column(
        key: const ValueKey('settings-cat-keys'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(l10n.apiKeysAndProviders),
          _buildMultiKeySection(),
        ],
      ),
      1 => Column(
        key: const ValueKey('settings-cat-ai'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(
            isVi ? 'Điều phối AI & bộ nhớ' : 'AI Orchestrator & Memory',
          ),
          _buildAiAndOrchestratorSection(),
        ],
      ),
      2 => Column(
        key: const ValueKey('settings-cat-shortcuts'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(
            isVi
                ? 'Lệnh tắt prompt & phím tắt'
                : 'Prompt & Keyboard Shortcuts',
          ),
          _buildShortcuts(),
        ],
      ),
      3 => Column(
        key: const ValueKey('settings-cat-appearance'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(
            isVi ? 'Dữ liệu JSON & giao diện' : 'Appearance, Language & JSON',
          ),
          _buildAppearance(mode),
          const SizedBox(height: 12),
          _buildLanguage(Localizations.localeOf(context)),
          const SizedBox(height: 12),
          _buildJsonDataSection(),
        ],
      ),
      _ => Column(
        key: const ValueKey('settings-cat-policies'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(l10n.systemInformation),
          _buildSystemInfo(),
        ],
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final colors = Theme.of(context).colorScheme;

    final categories = <({String label, IconData icon})>[
      (
        label: isVi ? 'API key' : 'API Keys',
        icon: Icons.vpn_key_outlined,
      ),
      (
        label: isVi ? 'AI & bộ nhớ' : 'AI & Memory',
        icon: Icons.auto_awesome_outlined,
      ),
      (
        label: isVi ? 'Lệnh tắt' : 'Shortcuts',
        icon: Icons.bolt_outlined,
      ),
      (
        label: isVi ? 'Giao diện & JSON' : 'Theme & Data',
        icon: Icons.palette_outlined,
      ),
      (
        label: isVi ? 'Chính sách' : 'Policies',
        icon: Icons.policy_outlined,
      ),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(_settingsChanged);
      },
      child: ValueListenableBuilder<AppThemeMode>(
        valueListenable: _themeManager.themeMode,
        builder: (context, mode, _) {
          final detailPane = SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isWide ? 28 : 14,
              isWide ? 20 : 12,
              isWide ? 28 : 14,
              32,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              child: _buildActiveCategorySection(
                _activeCategoryIndex,
                mode,
                l10n,
                isVi,
              ),
            ),
          );

          return Scaffold(
            appBar: AppBar(title: Text(l10n.settings)),
            body: _loading
                ? const Center(child: CircularProgressIndicator())
                : SafeArea(
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Material(
                                color: colors.surfaceContainerLow,
                                child: Container(
                                  width: 228,
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    16,
                                    12,
                                    16,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      right: BorderSide(
                                        color: Theme.of(context).dividerColor,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (var i = 0; i < categories.length; i++)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 4,
                                          ),
                                          child: ListTile(
                                            dense: true,
                                            selected: _activeCategoryIndex == i,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            selectedTileColor: colors
                                                .primaryContainer
                                                .withValues(alpha: 0.72),
                                            leading: Icon(
                                              categories[i].icon,
                                              size: 19,
                                              color: _activeCategoryIndex == i
                                                  ? colors.primary
                                                  : colors.onSurfaceVariant,
                                            ),
                                            title: Text(
                                              categories[i].label,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight:
                                                    _activeCategoryIndex == i
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                color: _activeCategoryIndex == i
                                                    ? colors.primary
                                                    : colors.onSurface,
                                              ),
                                            ),
                                            onTap: () => _selectCategory(i),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: AppBreakpoints.settingsMaxWidth,
                                    ),
                                    child: detailPane,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerLow,
                                  border: Border(
                                    bottom: BorderSide(
                                      color: Theme.of(context).dividerColor,
                                    ),
                                  ),
                                ),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      for (var i = 0; i < categories.length; i++)
                                        Padding(
                                          padding: EdgeInsets.only(
                                            right: i < categories.length - 1
                                                ? 8
                                                : 0,
                                          ),
                                          child: ChoiceChip(
                                            showCheckmark: false,
                                            visualDensity:
                                                VisualDensity.compact,
                                            avatar: Icon(
                                              categories[i].icon,
                                              size: 15,
                                              color: _activeCategoryIndex == i
                                                  ? colors.primary
                                                  : colors.onSurfaceVariant,
                                            ),
                                            label: Text(
                                              categories[i].label,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight:
                                                    _activeCategoryIndex == i
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                              ),
                                            ),
                                            selected: _activeCategoryIndex == i,
                                            onSelected: (_) =>
                                                _selectCategory(i),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(child: detailPane),
                            ],
                          ),
                  ),
          );
        },
      ),
    );
  }
}

class _ShortcutCaptureDialog extends StatefulWidget {
  final String title;
  const _ShortcutCaptureDialog({required this.title});

  @override
  State<_ShortcutCaptureDialog> createState() => _ShortcutCaptureDialogState();
}

class _ShortcutCaptureDialogState extends State<_ShortcutCaptureDialog> {
  String _value = '';
  String? _error;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isShiftPressed &&
        !HardwareKeyboard.instance.isAltPressed) {
      setState(() {
        _value = 'Esc';
        _error = null;
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.escape) {
      return KeyEventResult.handled;
    }
    final label = KeyboardShortcutsService.normalizeKey(key);
    final combo = KeyboardShortcutsService.formatCombination(
      key: label,
      control: HardwareKeyboard.instance.isControlPressed,
      shift: HardwareKeyboard.instance.isShiftPressed,
      alt: HardwareKeyboard.instance.isAltPressed,
    );
    setState(() {
      _value = combo;
      _error = KeyboardShortcutsService.isValidCombination(combo)
          ? null
          : AppLocalizations.of(context).invalidShortcut;
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Container(
          width: 340,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _value.isEmpty ? l10n.pressShortcut : _value,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 8),
              Text(l10n.shortcutInstruction),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _value.isNotEmpty && _error == null
              ? () => Navigator.pop(context, _value)
              : null,
          child: Text(l10n.apply),
        ),
      ],
    );
  }
}
