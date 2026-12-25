import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../core/app_dependencies.dart';
import '../core/app_policies.dart';
import '../core/app_season.dart';
import '../core/app_version.dart';
import '../core/constants.dart';
import '../core/locale_manager.dart';
import '../core/responsive.dart';
import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/ai_generation_config.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import '../models/memory_item.dart';
import '../services/api_key_pool_service.dart';
import '../services/app_command_palette.dart';
import '../services/custom_shortcuts_service.dart';
import '../services/floating_bubble_controller.dart';
import '../services/internal_plugin_service.dart';
import '../services/keyboard_shortcuts_service.dart';
import '../services/memory_service.dart';
import '../services/model_discovery_service.dart';
import '../services/settings_service.dart';
import '../services/wake_word_service.dart';
import '../widgets/alpha_icons.dart';
import '../widgets/alpha_signature_icons.dart';
import '../widgets/personal_profile_card.dart';
import '../widgets/api_key_dialogs.dart';
import '../widgets/api_key_guide_sheet.dart';
import 'api_bridge_screen.dart';
import 'model_stats_screen.dart';
import 'skills_hub_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends StatefulWidget {
  final int? initialCategoryIndex;
  final bool embedded;
  final VoidCallback? onClose;
  final ValueChanged<int>? onOpenStorage;
  final VoidCallback? onOpenModulePlugins;

  const SettingsScreen({
    super.key,
    this.initialCategoryIndex,
    this.embedded = false,
    this.onClose,
    this.onOpenStorage,
    this.onOpenModulePlugins,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _service = SettingsService();
  final _poolService = ApiKeyPoolService();
  final _modelDiscovery = ModelDiscoveryService();
  final _customShortcutsService = CustomShortcutsService();
  final _memoryService = MemoryService();
  final _memoryController = TextEditingController();
  final ThemeManager _themeManager = ThemeManager();
  final LocaleManager _localeManager = LocaleManager();

  int _activeCategoryIndex = 0;
  bool _showingDetail = false;
  int _loadSeq = 0;
  final _pluginService = InternalPluginService();

  bool _settingsChanged = false;
  bool _loading = true;
  Map<String, String> _shortcuts = {};
  List<PromptShortcut> _promptShortcuts = [];

  List<ApiKeyAccount> _accounts = [];
  List<MemoryItem> _memories = [];
  List<MemoryRelation> _relations = [];
  WorkMode _workMode = WorkMode.chat;
  bool _bubbleEnabled = AssistantDefaults.bubbleEnabled;
  int _bubbleAutoTuckSeconds = AssistantDefaults.bubbleAutoTuckSeconds;
  bool _wakeWordEnabled = AssistantDefaults.wakeWordEnabled;
  String _wakeWordPhrase = AssistantDefaults.wakeWordPhrase;
  bool _wakeWordAutoListenPrompt = AssistantDefaults.wakeWordAutoListenPrompt;
  final _wakeWordController = TextEditingController();
  final _hubScrollController = ScrollController();
  double _hubScrollOffset = 0.0;
  RotationStrategy _rotationStrategy = RotationStrategy.smartFallback;
  KeyTierPreference _keyTierPreference = KeyTierPreference.autoBySensitivity;
  bool _conciseSystemPrompt = false;
  bool _autoRecallEnabled = true;
  bool _autoBranchEnabled = false;
  bool _localModelBusy = false;
  int? _localModelSizeBytes;
  final Map<String, KeyValidationResult> _validationResults = {};
  final Set<String> _validatingKeyIds = {};

  @override
  void initState() {
    super.initState();
    if (widget.initialCategoryIndex != null) {
      _activeCategoryIndex = widget.initialCategoryIndex!.clamp(0, 6);
      _showingDetail = true;
    }
    AppSettingsEvents.revision.addListener(_onExternalSettingsChanged);
    _load();
  }

  void _onExternalSettingsChanged() {
    if (!mounted) return;
    _load();
  }

  Future<void> _load() async {
    final reqId = ++_loadSeq;
    final values = await Future.wait([
      _poolService.loadAccounts(),
      _poolService.loadRotationStrategy(),
      _poolService.loadKeyTierPreference(),
      _service.getConciseSystemPrompt(),
      _service.getAutoRecallEnabled(),
      _service.getKeyboardShortcuts(),
      _customShortcutsService.loadShortcuts(),
      _service.getAutoBranchEnabled(),
      _service.getWorkMode(),
      _service.getBubbleEnabled(),
      _service.getBubbleAutoTuckSeconds(),
      _service.getWakeWordEnabled(),
      _service.getWakeWordPhrase(),
      _service.getWakeWordAutoListenPrompt(),
    ]);

    if (!mounted || reqId != _loadSeq) return;
    final wakePhrase = values[12] as String;
    final prevPhrase = _wakeWordPhrase;
    if (_wakeWordController.text.isEmpty ||
        _wakeWordController.text.trim() == prevPhrase) {
      _wakeWordController.text = wakePhrase;
    }
    setState(() {
      _accounts = values[0] as List<ApiKeyAccount>;
      _rotationStrategy = values[1] as RotationStrategy;
      _keyTierPreference = values[2] as KeyTierPreference;
      _conciseSystemPrompt = values[3] as bool;
      _autoRecallEnabled = values[4] as bool;
      _shortcuts = values[5] as Map<String, String>;
      _promptShortcuts = values[6] as List<PromptShortcut>;
      _autoBranchEnabled = values[7] as bool;
      _workMode = values[8] as WorkMode;
      _bubbleEnabled = values[9] as bool;
      _bubbleAutoTuckSeconds = values[10] as int;
      _wakeWordEnabled = values[11] as bool;
      _wakeWordPhrase = wakePhrase;
      _wakeWordAutoListenPrompt = values[13] as bool;
      _loading = false;
    });

    // Hydrate SQLite memories & conversation count asynchronously so initial
    // Settings paint is never delayed on native FFI isolate startup.
    await _loadDbData();
    if (!kIsWeb) {
      final size = await localAi.getActiveModelSizeBytes();
      if (mounted) {
        setState(() => _localModelSizeBytes = size);
      }
    }
  }

  String _formatModelSize(int? bytes) {
    if (bytes == null || bytes <= 0) return '—';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(2)} GB';
    return '${mb.toStringAsFixed(1)} MB';
  }

  bool get _isDesktopModelManagementSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<void> _exportLocalModel() async {
    if (!_isDesktopModelManagementSupported || _localModelBusy) return;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final targetUri = await FilePicker.pickDirectory(
      dialogTitle: isVi
          ? 'Chọn thư mục lưu model .gguf'
          : 'Select folder to export .gguf model',
    );
    if (targetUri == null || !mounted) return;
    final targetDir = targetUri.scheme == 'file'
        ? targetUri.toFilePath()
        : targetUri.toString();
    if (targetDir.isEmpty) return;
    setState(() => _localModelBusy = true);
    try {
      final safeName = localAi.activeModelName
          .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_');
      final fileName = safeName.toLowerCase().endsWith('.gguf')
          ? safeName
          : '${safeName.isEmpty ? 'Alpha_AI' : safeName}.gguf';
      final sep = targetDir.contains('\\') ? '\\' : '/';
      final dest = '$targetDir$sep$fileName';
      await localAi.exportActiveModelTo(dest);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi ? 'Đã trích xuất model tới $dest' : 'Exported model to $dest',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _localModelBusy = false);
    }
  }

  Future<void> _importLocalModel() async {
    if (!_isDesktopModelManagementSupported || _localModelBusy) return;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final file = await FilePicker.pickFile(
      dialogTitle: isVi ? 'Chọn tệp model .gguf' : 'Select .gguf model file',
      type: FileType.any,
    );
    final path = file?.path;
    final name = file?.name;
    if (path == null || path.isEmpty || !mounted) return;
    setState(() => _localModelBusy = true);
    try {
      await localAi.importCustomModel(path, displayName: name);
      final size = await localAi.getActiveModelSizeBytes();
      if (!mounted) return;
      setState(() {
        _localModelSizeBytes = size;
        _settingsChanged = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã nhập và kích hoạt ${localAi.activeModelName}!'
                : 'Imported and activated ${localAi.activeModelName}!',
          ),
        ),
      );
    } catch (e) {
      final size = await localAi.getActiveModelSizeBytes();
      if (!mounted) return;
      setState(() => _localModelSizeBytes = size);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _localModelBusy = false);
    }
  }

  Future<void> _resetLocalModel() async {
    if (kIsWeb || _localModelBusy) return;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    setState(() => _localModelBusy = true);
    try {
      await localAi.resetToDefaultModel();
      final size = await localAi.getActiveModelSizeBytes();
      if (!mounted) return;
      setState(() {
        _localModelSizeBytes = size;
        _settingsChanged = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã khôi phục ${LocalAiConstants.modelName} mặc định.'
                : 'Restored default ${LocalAiConstants.modelName}.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _localModelBusy = false);
    }
  }

  Future<void> _loadDbData() async {
    try {
      final memories = await _memoryService.loadMemories();
      final relations = await _memoryService.loadRelations();
      if (!mounted) return;
      setState(() {
        _memories = memories;
        _relations = relations;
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
    if (!_showingDetail && _hubScrollController.hasClients) {
      _hubScrollOffset = _hubScrollController.offset;
    }
    setState(() {
      _activeCategoryIndex = index;
      _showingDetail = true;
    });
  }

  void _returnToHub() {
    setState(() => _showingDetail = false);
    final target = _hubScrollOffset;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_hubScrollController.hasClients) return;
      final clamped = target.clamp(
        0.0,
        _hubScrollController.position.maxScrollExtent,
      );
      _hubScrollController.jumpTo(clamped);
    });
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

  Future<void> _setWorkMode(WorkMode mode) async {
    await _service.saveWorkMode(mode);
    AppSettingsEvents.notifyChanged();
    if (!mounted) return;
    setState(() {
      _workMode = mode;
      _settingsChanged = true;
    });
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

  Future<void> _selectTheme(AppThemeMode mode) => _themeManager.setTheme(mode);

  String _themeName(AppLocalizations l10n, AppThemeMode mode) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return switch (mode) {
      AppThemeMode.system => l10n.systemMode,
      AppThemeMode.light => l10n.lightMode,
      AppThemeMode.dark => l10n.darkMode,
      AppThemeMode.gray => l10n.grayMode,
      AppThemeMode.seasonal =>
        '${isVi ? "4 mùa" : "Seasonal"} (${_themeManager.activeSeason().label(isVi: isVi)})',
    };
  }

  AppColorPalette _paletteFor(
    AppThemeMode mode,
    Brightness platformBrightness,
  ) => switch (mode) {
    AppThemeMode.system =>
      platformBrightness == Brightness.light ? AppColors.light : AppColors.dark,
    AppThemeMode.light => AppColors.light,
    AppThemeMode.dark => AppColors.dark,
    AppThemeMode.gray => AppColors.gray,
    AppThemeMode.seasonal => _themeManager.activeSeason().palette,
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
                                    AlphaIcon(
                                      AlphaIcons.themeSystem,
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
                                    AlphaIcon(
                                      AlphaIcons.checkCircle,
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
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final currentSeason = _themeManager.activeSeason();
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final s in AppSeason.values)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: s == currentSeason
                              ? s.accentColor.withValues(alpha: 0.16)
                              : colors.surfaceContainerHighest.withValues(
                                  alpha: 0.5,
                                ),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: s == currentSeason
                                ? s.accentColor
                                : colors.outlineVariant,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AlphaIcon(
                              s == currentSeason
                                  ? AlphaIcons.sparkles
                                  : AlphaIcons.lock,
                              size: 12,
                              color: s == currentSeason
                                  ? s.accentColor
                                  : colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              s.label(isVi: isVi),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: s == currentSeason
                                    ? s.accentColor
                                    : colors.onSurfaceVariant,
                                fontWeight: s == currentSeason
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<bool>(
              valueListenable: _themeManager.seasonalEffectsEnabled,
              builder: (context, enabled, _) => SwitchListTile(
                key: const ValueKey('settings-seasonal-effects-switch'),
                contentPadding: EdgeInsets.zero,
                secondary: const AlphaIcon(AlphaIcons.sparkles, size: 20),
                title: Text(
                  isVi ? 'Hiệu ứng nâng cao' : 'Enhanced seasonal effects',
                ),
                subtitle: Text(
                  isVi
                      ? 'Hiển thị hiệu ứng theo mùa hiện tại (vd: tuyết rơi vào mùa đông).'
                      : 'Ambient effects for the current season (e.g. winter snowfall).',
                  style: theme.textTheme.bodySmall,
                ),
                value: enabled,
                onChanged: _themeManager.setSeasonalEffectsEnabled,
              ),
            ),
            const Divider(height: 20),
            ValueListenableBuilder<AppIconPack>(
              valueListenable: _themeManager.iconPack,
              builder: (context, activePack, _) {
                final currentSeason = _themeManager.activeSeason();
                final packs = <(AppIconPack, String)>[
                  (
                    AppIconPack.defaultFlutter,
                    isVi ? 'Mặc định (Flutter)' : 'Flutter Default',
                  ),
                  (AppIconPack.alpha, 'Alpha'),
                  (AppIconPack.minimal, isVi ? 'Tối giản' : 'Minimal'),
                  (
                    AppIconPack.seasonal,
                    '${isVi ? "4 mùa" : "Seasonal"} (${currentSeason.label(isVi: isVi)})',
                  ),
                ];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isVi ? 'Bộ biểu tượng' : 'Icon Pack',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (pack, label) in packs)
                          ChoiceChip(
                            key: ValueKey('settings-icon-pack-${pack.name}'),
                            label: Text(label),
                            selected: activePack == pack,
                            onSelected: (_) => _themeManager.setIconPack(pack),
                          ),
                      ],
                    ),
                  ],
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
                FilledButton.icon(
                  onPressed: () => _addOrEditKey(),
                  icon: const AlphaIcon(AlphaIcons.add, size: 18),
                  label: Text(l10n.addApiKey),
                ),
              ],
            ),
            if (_workMode == WorkMode.dev) ...[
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
            ],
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
                    AlphaSignatureIcon.freeKey(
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
                  icon: const AlphaIcon(AlphaIcons.add, size: 16),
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
                  icon: AlphaIcon(
                    hasSlot1 ? AlphaIcons.shieldCheck : AlphaIcons.lock,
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
                          AlphaIcon(
                            AlphaIcons.hub,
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
                if (_workMode == WorkMode.dev) ...[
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
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _surface(
          child: Padding(
            key: const ValueKey('local-ai-model-card'),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AlphaSignatureIcon.localAi(size: 19, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isVi
                            ? '${LocalAiConstants.modelName} (Local)'
                            : '${LocalAiConstants.modelName} (Local)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!kIsWeb)
                      Text(
                        _formatModelSize(_localModelSizeBytes),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  kIsWeb
                      ? (isVi
                            ? 'Bản Web không hỗ trợ chạy model GGUF cục bộ.'
                            : 'Local GGUF models are unavailable on Web.')
                      : !_isDesktopModelManagementSupported
                      ? (isVi
                            ? 'Đang dùng: ${localAi.activeModelName} (tính năng xuất/nhập tệp .gguf chỉ hỗ trợ trên Windows, Linux và macOS).'
                            : 'Active: ${localAi.activeModelName} (custom .gguf export/import is available on Windows, Linux, and macOS).')
                      : (isVi
                            ? 'Model đang dùng: ${localAi.activeModelName}'
                            : 'Active model: ${localAi.activeModelName}'),
                  style: theme.textTheme.bodySmall,
                ),
                if (_isDesktopModelManagementSupported) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('local-model-export-btn'),
                        onPressed: _localModelBusy ? null : _exportLocalModel,
                        icon: const AlphaIcon(AlphaIcons.fileDownload, size: 17),
                        label: Text(
                          isVi ? 'Trích xuất model' : 'Export Model',
                        ),
                      ),
                      FilledButton.tonalIcon(
                        key: const ValueKey('local-model-import-btn'),
                        onPressed: _localModelBusy ? null : _importLocalModel,
                        icon: const AlphaIcon(AlphaIcons.fileUpload, size: 17),
                        label: Text(
                          isVi ? 'Nhập model' : 'Import Model',
                        ),
                      ),
                      if (localAi.isUsingCustomModel)
                        TextButton.icon(
                          key: const ValueKey('local-model-reset-btn'),
                          onPressed: _localModelBusy ? null : _resetLocalModel,
                          icon: const AlphaIcon(AlphaIcons.restore, size: 17),
                          label: Text(
                            isVi ? 'Khôi phục mặc định' : 'Restore Default',
                          ),
                        ),
                    ],
                  ),
                ],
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
                    AlphaIcon(
                      AlphaIcons.reasoning,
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
                            icon: AlphaIcon(
                              AlphaIcons.delete,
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
        const SizedBox(height: 12),
        PersonalProfileCard(
          onSettingsChanged: () {
            if (mounted) _settingsChanged = true;
          },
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
                AlphaIcon(AlphaIcons.explore, size: 17, color: colors.primary),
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
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => showProviderQuickGuideDialog(
                      context,
                      preset,
                      onAddKeyNow: () =>
                          _addOrEditKey(initialProviderId: preset.id),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          if (preset.hasFreeTier)
                            AlphaSignatureIcon.freeKey(
                              size: 18,
                              color: statusColors?.success ?? colors.primary,
                            )
                          else
                            AlphaSignatureIcon.paidKey(
                              size: 18,
                              color: colors.tertiary,
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              preset.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          AlphaIcon(
                            AlphaIcons.chevronRight,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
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
                    : const AlphaIcon(AlphaIcons.verified, size: 16),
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
                    icon: const AlphaIcon(AlphaIcons.arrowUp, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: l10n.moveDown,
                    onPressed: index < _accounts.length - 1
                        ? () => _moveAccount(index, 1)
                        : null,
                    icon: const AlphaIcon(AlphaIcons.arrowDown, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: l10n.editKey,
                    onPressed: () => _addOrEditKey(existing: account),
                    icon: const AlphaIcon(AlphaIcons.edit, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: l10n.deleteKey,
                    onPressed: () => _deleteAccount(account),
                    icon: AlphaIcon(
                      AlphaIcons.delete,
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
                  const AlphaIcon(AlphaIcons.brokenImage, size: 72),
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
                    AlphaIcon(
                      AlphaIcons.shieldCheck,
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
                        'Source-Available',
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
                      ? 'Alpha công khai mã nguồn theo giấy phép Source-Available (Non-Commercial Research & Security Audit License v1.0) tại github.com/ngkyann/Alpha để kiểm chứng tính an toàn và học hỏi cá nhân; nghiêm cấm thương mại hoặc phân phối lại. Toàn bộ API key, lịch sử trò chuyện, bộ nhớ AI và thống kê P/P được lưu cục bộ 100% trên thiết bị.'
                      : 'Alpha is published under a strict Source-Available (Non-Commercial Research & Security Audit License v1.0) at github.com/ngkyann/Alpha for security auditing and personal learning; commercial use and redistribution are prohibited. All API keys, chat logs, AI memories, and telemetry reside 100% locally on your device.',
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
                key: const ValueKey('settings-policies-open-atl-tile'),
                leading: const AlphaIcon(AlphaIcons.plugin),
                title: Text(
                  isVi ? 'ATL & plugin nội bộ' : 'ATL & Internal Plugins',
                ),
                subtitle: Text(
                  isVi
                      ? 'Quản lý phiên bản, cập nhật và bật/tắt ATL trong Module → Plugins.'
                      : 'Manage version, updates, and toggles in Module → Plugins.',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: const AlphaIcon(AlphaIcons.chevronRight),
                onTap: () {
                  if (widget.onOpenModulePlugins != null) {
                    widget.onOpenModulePlugins!();
                    return;
                  }
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SkillsHubScreen(initialTabIndex: 1),
                    ),
                  );
                },
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const AlphaIcon(AlphaIcons.info),
                title: const Text('Alpha'),
                subtitle: Text(l10n.alphaAiAssistant),
                trailing: const AlphaIcon(AlphaIcons.expand, size: 18),
                onTap: _showAlphaLogo,
              ),
              ListTile(
                leading: const AlphaIcon(AlphaIcons.tag),
                title: Text(l10n.appVersion),
                subtitle: Text(AppVersion.display),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              for (final doc in AppPolicyDocument.values)
                ListTile(
                  leading: AlphaIcon(switch (doc) {
                    AppPolicyDocument.privacy => AlphaIcons.privacy,
                    AppPolicyDocument.terms => AlphaIcons.terms,
                    AppPolicyDocument.security => AlphaIcons.shield,
                  }),
                  title: Text(AppPolicies.title(doc, isVi: isVi)),
                  subtitle: Text(
                    AppPolicies.summary(doc, isVi: isVi),
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const AlphaIcon(AlphaIcons.chevronRight),
                  onTap: () => AppPolicies.showPolicyDialog(context, doc),
                ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                key: const ValueKey('settings-source-repo-tile'),
                leading: const AlphaIcon(AlphaIcons.code),
                title: Text(
                  isVi
                      ? 'Mã nguồn (Source-Available)'
                      : 'Source Code (Source-Available)',
                ),
                subtitle: const Text('https://github.com/ngkyann/Alpha'),
                trailing: const AlphaIcon(AlphaIcons.openInNew, size: 18),
                onTap: () async {
                  try {
                    final uri = Uri.parse('https://github.com/ngkyann/Alpha');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('$e')),
                    );
                  }
                },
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
                  icon: const AlphaIcon(AlphaIcons.add, size: 17),
                  label: Text(isVi ? 'Thêm' : 'Add'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isVi
                  ? 'Gõ /lệnh để chèn nhanh mẫu prompt.'
                  : 'Type /command to quickly insert prompt templates.',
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
                          icon: const AlphaIcon(AlphaIcons.edit, size: 18),
                          onPressed: () => _showPromptShortcutEditor(
                            existing: _promptShortcuts[i],
                          ),
                        ),
                        if (!_promptShortcuts[i].isBuiltIn)
                          IconButton(
                            tooltip: l10n.delete,
                            visualDensity: VisualDensity.compact,
                            icon: AlphaIcon(
                              AlphaIcons.delete,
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
                  icon: const AlphaIcon(AlphaIcons.edit, size: 18),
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
              leading: const AlphaIcon(AlphaIcons.keyboard),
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
                      AlphaIcon(
                        AlphaIcons.check,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                  ],
                ),
              ),
            )
            .toList(),
        child: ListTile(
          leading: const AlphaIcon(AlphaIcons.language),
          title: Text(l10n.language),
          subtitle: Text(languageName(locale.languageCode)),
          trailing: const AlphaIcon(AlphaIcons.expandMore),
        ),
      ),
    );
  }

  @override
  void dispose() {
    AppSettingsEvents.revision.removeListener(_onExternalSettingsChanged);
    _memoryController.dispose();
    _wakeWordController.dispose();
    _hubScrollController.dispose();
    super.dispose();
  }

  Widget _buildBubbleAndWakeWordSection(bool isVi) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final phraseValid = SettingsService.isValidWakeWordPhrase(
      _wakeWordController.text,
    );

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
                  key: const ValueKey('settings-bubble-switch'),
                  contentPadding: EdgeInsets.zero,
                  value: _bubbleEnabled,
                  title: Text(
                    isVi ? 'Bong bóng chat AI nổi' : 'Floating AI Chat Bubble',
                  ),
                  subtitle: Text(
                    isVi
                        ? 'Tự ẩn cạnh sau $_bubbleAutoTuckSeconds giây • Chạm 1 đánh thức, chạm 2 mở khung chat.'
                        : 'Auto-tucks after ${_bubbleAutoTuckSeconds}s • Tap once to wake, twice to open.',
                    style: theme.textTheme.bodySmall,
                  ),
                  onChanged: (value) async {
                    if (value && WakeWordService.supportsNativeOverlay) {
                      final allowed =
                          await WakeWordService.hasOverlayPermission();
                      if (!allowed) {
                        await WakeWordService.requestOverlayPermission();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isVi
                                  ? 'Hãy cấp quyền "Hiển thị trên ứng dụng khác" để bật bong bóng chat nổi.'
                                  : 'Grant "Display over other apps" permission to enable the floating bubble.',
                            ),
                          ),
                        );
                        return;
                      }
                      await _service.saveBubbleEnabled(true);
                      FloatingBubbleController.instance.setConversationContext(
                        conversationId: null,
                        isTemporaryChat: true,
                        title: isVi ? 'Trò chuyện tạm thời (24h)' : 'Temp Chat (24h)',
                      );
                      FloatingBubbleController.instance.configure(
                        enabled: true,
                        autoTuckSeconds: _bubbleAutoTuckSeconds,
                      );
                      await WakeWordService.syncNativeOverlay(
                        enabled: true,
                        conversationId: null,
                        isTempChat: true,
                        title: isVi ? 'Trò chuyện tạm thời (24h)' : 'Temp Chat (24h)',
                        autoTuckSeconds: _bubbleAutoTuckSeconds,
                        minimizeApp: true,
                      );
                    } else {
                      await _service.saveBubbleEnabled(value);
                      FloatingBubbleController.instance.configure(
                        enabled: value,
                      );
                      if (WakeWordService.supportsNativeOverlay && !value) {
                        await WakeWordService.syncNativeOverlay(enabled: false);
                      }
                    }
                    if (!mounted) return;
                    setState(() {
                      _bubbleEnabled = value;
                      _settingsChanged = true;
                    });
                  },
                ),
                if (WakeWordService.supportsNativeOverlay)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () =>
                          WakeWordService.requestOverlayPermission(),
                      icon: const AlphaIcon(AlphaIcons.settings, size: 16),
                      label: Text(
                        isVi
                            ? 'Mở cài đặt quyền hiển thị nổi'
                            : 'Open overlay permission settings',
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isVi ? 'Thời gian tự ẩn cạnh' : 'Auto-tuck delay',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                    Text(
                      '${_bubbleAutoTuckSeconds}s',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _bubbleAutoTuckSeconds.toDouble().clamp(
                    FloatingBubbleController.minAutoTuckSeconds.toDouble(),
                    FloatingBubbleController.maxAutoTuckSeconds.toDouble(),
                  ),
                  min: FloatingBubbleController.minAutoTuckSeconds.toDouble(),
                  max: FloatingBubbleController.maxAutoTuckSeconds.toDouble(),
                  divisions:
                      FloatingBubbleController.maxAutoTuckSeconds -
                      FloatingBubbleController.minAutoTuckSeconds,
                  label: '${_bubbleAutoTuckSeconds}s',
                  onChanged: (v) {
                    setState(() => _bubbleAutoTuckSeconds = v.round());
                  },
                  onChangeEnd: (v) async {
                    final sec = v.round();
                    await _service.saveBubbleAutoTuckSeconds(sec);
                    FloatingBubbleController.instance.configure(
                      autoTuckSeconds: sec,
                    );
                    if (mounted) _settingsChanged = true;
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
                SwitchListTile(
                  key: const ValueKey('settings-wakeword-switch'),
                  contentPadding: EdgeInsets.zero,
                  value: _wakeWordEnabled,
                  title: Text(
                    isVi
                        ? 'Gọi trợ lý bằng khẩu lệnh'
                        : 'Wake Word Assistant',
                  ),
                  subtitle: Text(
                    isVi
                        ? 'Dùng sherpa_onnx offline (chỉ tiếng Anh, mặc định tắt).'
                        : 'Offline sherpa_onnx engine (English phrases only, off by default).',
                    style: theme.textTheme.bodySmall,
                  ),
                  onChanged: (value) async {
                    if (value) {
                      final perm = await WakeWordService.requestMicPermission();
                      if (perm == MicPermissionResult.denied ||
                          perm == MicPermissionResult.permanentlyDenied) {
                        if (perm == MicPermissionResult.denied) {
                          await WakeWordService.openMicPermissionSettings();
                        }
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isVi
                                  ? 'Cần cấp quyền micro trong Cài đặt để bật gọi trợ lý.'
                                  : 'Grant microphone permission in Settings to enable Wake Word.',
                            ),
                          ),
                        );
                        return;
                      }
                    }
                    await _service.saveWakeWordEnabled(value);
                    await _pluginService.setEnabled(
                      InternalPluginService.wakeWordId,
                      value,
                    );
                    AppSettingsEvents.notifyChanged();
                    if (!mounted) return;
                    setState(() {
                      _wakeWordEnabled = value;
                      _settingsChanged = true;
                    });
                  },
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => WakeWordService.openMicPermissionSettings(),
                    icon: const AlphaIcon(AlphaIcons.settings, size: 16),
                    label: Text(
                      isVi
                          ? 'Mở cài đặt quyền micro'
                          : 'Open microphone settings',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _wakeWordController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: isVi
                        ? 'Khẩu lệnh tiếng Anh'
                        : 'English Wake Phrase',
                    hintText: AssistantDefaults.wakeWordPhrase,
                    helperText: isVi
                        ? 'Chỉ chữ cái Latin không dấu, tối thiểu 2 từ.'
                        : 'ASCII English words only, minimum 2 words.',
                    errorText: phraseValid
                        ? null
                        : (isVi
                              ? 'Khẩu lệnh phải gồm ít nhất 2 từ tiếng Anh.'
                              : 'Enter at least 2 ASCII English words.'),
                    suffixIcon: TextButton(
                      onPressed: phraseValid
                          ? () async {
                              final phrase = _wakeWordController.text.trim();
                              await _service.saveWakeWordPhrase(phrase);
                              if (!mounted) return;
                              setState(() {
                                _wakeWordPhrase = phrase;
                                _settingsChanged = true;
                              });
                            }
                          : null,
                      child: Text(isVi ? 'Lưu' : 'Save'),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _wakeWordAutoListenPrompt,
                  title: Text(
                    isVi
                        ? 'Tự nghe câu hỏi sau khi mở bong bóng'
                        : 'Auto-listen prompt after wake',
                  ),
                  onChanged: (value) async {
                    await _service.saveWakeWordAutoListenPrompt(value);
                    if (!mounted) return;
                    setState(() {
                      _wakeWordAutoListenPrompt = value;
                      _settingsChanged = true;
                    });
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  isVi
                      ? 'Lưu ý nền tảng: Android cần Foreground Service micro; máy tính chạy khi app mở; iOS không hỗ trợ nghe nền (dùng Siri Shortcuts); Web chỉ nghe khi tab đang mở.'
                      : 'Platform note: Android uses a microphone foreground service; Desktop runs while Alpha is open; iOS restricts background mic (use Siri Shortcuts); Web listens only while the tab is open.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWorkModeSection(bool isVi) {
    final theme = Theme.of(context);
    return _surface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isVi
                  ? 'Chọn chế độ hiển thị phù hợp. Chuyển đổi không làm mất dữ liệu hay cấu hình nâng cao.'
                  : 'Choose how Alpha presents controls. Switching modes never deletes your data or advanced settings.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SegmentedButton<WorkMode>(
              key: const ValueKey('settings-work-mode-segmented'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: WorkMode.chat,
                  icon: AlphaSignatureIcon.chatBubble(size: 17),
                  label: Text('Chat Mode'),
                ),
                ButtonSegment(
                  value: WorkMode.dev,
                  icon: AlphaIcon(AlphaIcons.developerMode, size: 17),
                  label: Text('Dev Mode'),
                ),
              ],
              selected: {_workMode},
              onSelectionChanged: (sel) => _setWorkMode(sel.first),
            ),
            const SizedBox(height: 12),
            Text(
              _workMode == WorkMode.chat
                  ? (isVi
                        ? 'Chat Mode: ưu tiên gọn gàng, dùng ngay — ẩn công cụ chuyên sâu như Thống kê model, Cổng API cục bộ, ATL, JSON và thông số nâng cao.'
                        : 'Chat Mode: streamlined everyday chat — hides advanced tools such as Model Analytics, Local API Gateway, ATL, JSON, and raw tuning.')
                  : (isVi
                        ? 'Dev Mode: mở khóa toàn bộ công cụ nâng cao (Thống kê model, Cổng API cục bộ, ATL, 2 ngăn key, Chiến lược xoay, JSON Backup, chi tiết lỗi API).'
                        : 'Dev Mode: unlocks all advanced controls (Model Analytics, Local API Gateway, ATL, 2-slot key routing, rotation strategy, JSON backup, raw error details).'),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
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
            isVi ? 'Lệnh tắt' : 'Shortcuts',
          ),
          _buildShortcuts(),
        ],
      ),
      3 => Column(
        key: const ValueKey('settings-cat-appearance'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(
            isVi ? 'Giao diện' : 'Theme',
          ),
          _buildAppearance(mode),
          const SizedBox(height: 12),
          _buildLanguage(Localizations.localeOf(context)),
        ],
      ),
      5 => Column(
        key: const ValueKey('settings-cat-assistant'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(
            isVi
                ? 'Bong bóng chat & gọi trợ lý'
                : 'Floating Bubble & Wake Word',
          ),
          _buildBubbleAndWakeWordSection(isVi),
        ],
      ),
      6 => Column(
        key: const ValueKey('settings-cat-workmode'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(isVi ? 'Chế độ làm việc' : 'Work Mode'),
          _buildWorkModeSection(isVi),
        ],
      ),
      _ => Column(
        key: const ValueKey('settings-cat-policies'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(
            isVi ? 'Chính sách & mã nguồn' : 'Policies & Source Code',
          ),
          _buildSystemInfo(),
        ],
      ),
    };
  }

  Widget _buildVerticalMenuList({
    required bool isVi,
    required bool isWide,
    required ColorScheme colors,
  }) {
    final isDev = _workMode == WorkMode.dev;

    Widget navTile({
      required Key key,
      required AlphaGlyph icon,
      required String title,
      String? subtitle,
      bool selected = false,
      Widget? trailing,
      VoidCallback? onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: ListTile(
          key: key,
          dense: isWide,
          enabled: onTap != null,
          selected: isWide && selected,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          selectedTileColor: colors.primaryContainer.withValues(alpha: 0.72),
          leading: AlphaIcon(
            icon,
            size: 20,
            color: (isWide && selected)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: isWide ? 13.5 : 15,
              fontWeight: (isWide && selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
            ),
          ),
          subtitle: subtitle != null
              ? Text(subtitle, style: Theme.of(context).textTheme.bodySmall)
              : null,
          trailing: trailing ??
              (!isWide && onTap != null
                  ? const AlphaIcon(AlphaIcons.chevronRight, size: 20)
                  : null),
          onTap: onTap,
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(isWide ? 12 : 14, 14, isWide ? 12 : 14, 24),
      children: [
        // 1. Work Mode
        navTile(
          key: const ValueKey('settings-nav-workmode'),
          icon: isDev
              ? AlphaIcons.developerMode
              : AlphaIcons.chatBubble,
          title: isVi ? 'Chế độ làm việc' : 'Work Mode',
          subtitle: isDev ? 'Dev Mode' : 'Chat Mode',
          selected: _activeCategoryIndex == 6,
          onTap: () => _selectCategory(6),
        ),
        // 2. Account placeholder
        navTile(
          key: const ValueKey('settings-nav-account'),
          icon: AlphaIcons.account,
          title: isVi ? 'Tài khoản (Sắp ra mắt)' : 'Account (Coming Soon)',
          subtitle: isVi
              ? 'Đồng bộ Zero-Knowledge E2EE ở bản sau.'
              : 'Zero-Knowledge E2EE sync planned.',
          onTap: null,
        ),
        const Divider(height: 16),
        // 3. API Keys
        navTile(
          key: const ValueKey('settings-nav-keys'),
          icon: AlphaIcons.key,
          title: isVi ? 'API Keys' : 'API Keys',
          selected: _activeCategoryIndex == 0,
          onTap: () => _selectCategory(0),
        ),
        // 4. AI & Memory
        navTile(
          key: const ValueKey('settings-nav-ai'),
          icon: AlphaIcons.sparkles,
          title: isVi ? 'AI & Memory' : 'AI & Memory',
          selected: _activeCategoryIndex == 1,
          onTap: () => _selectCategory(1),
        ),
        // 5. Model Stats (Dev Mode only)
        if (isDev)
          navTile(
            key: const ValueKey('settings-nav-stats'),
            icon: AlphaIcons.analytics,
            title: isVi ? 'Thống kê model' : 'Model Analytics',
            trailing: const AlphaIcon(AlphaIcons.chevronRight, size: 18),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const ModelStatsScreen()),
            ),
          ),
        // 6. Local API Gateway (Dev Mode only)
        if (isDev)
          navTile(
            key: const ValueKey('settings-nav-api-bridge'),
            icon: AlphaIcons.api,
            title: isVi ? 'Cổng API cục bộ' : 'Local API Gateway',
            trailing: const AlphaIcon(AlphaIcons.chevronRight, size: 18),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const ApiBridgeScreen()),
            ),
          ),
        // 7. Shortcuts
        navTile(
          key: const ValueKey('settings-nav-shortcuts'),
          icon: AlphaIcons.bolt,
          title: isVi ? 'Lệnh tắt' : 'Shortcuts',
          selected: _activeCategoryIndex == 2,
          onTap: () => _selectCategory(2),
        ),
        // 8. Bubble & Wake Word
        navTile(
          key: const ValueKey('settings-nav-assistant'),
          icon: AlphaIcons.voice,
          title: isVi
              ? 'Bong bóng chat & gọi trợ lý'
              : 'Bubble & Wake Word',
          subtitle: _wakeWordPhrase,
          selected: _activeCategoryIndex == 5,
          onTap: () => _selectCategory(5),
        ),
        // 9. Theme
        navTile(
          key: const ValueKey('settings-nav-theme'),
          icon: AlphaIcons.palette,
          title: isVi ? 'Giao diện' : 'Theme',
          selected: _activeCategoryIndex == 3,
          onTap: () => _selectCategory(3),
        ),
        // 10. Policies & Source Code
        navTile(
          key: const ValueKey('settings-nav-policies'),
          icon: AlphaIcons.policy,
          title: isVi ? 'Chính sách & mã nguồn' : 'Policies & Source Code',
          selected: _activeCategoryIndex == 4,
          onTap: () => _selectCategory(4),
        ),
      ],
    );
  }

  Widget _buildGroupedHubMenu({
    required bool isVi,
    required ColorScheme colors,
  }) {
    final isDev = _workMode == WorkMode.dev;

    Widget groupCard(List<Widget> tiles) {
      return _surface(
        child: Column(
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              tiles[i],
              if (i < tiles.length - 1)
                const Divider(height: 1, indent: 56, endIndent: 16),
            ],
          ],
        ),
      );
    }

    Widget hubTile({
      required Key key,
      required AlphaGlyph icon,
      required String title,
      String? subtitle,
      VoidCallback? onTap,
    }) {
      return ListTile(
        key: key,
        enabled: onTap != null,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        leading: AlphaIcon(
          icon,
          size: 21,
          color: onTap == null ? colors.onSurfaceVariant : colors.primary,
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              )
            : null,
        trailing: onTap != null
            ? AlphaIcon(
                AlphaIcons.chevronRight,
                size: 18,
                color: colors.onSurfaceVariant,
              )
            : null,
        onTap: onTap,
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          key: const ValueKey('settings-hub-menu'),
          controller: _hubScrollController,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            groupCard([
              hubTile(
                key: const ValueKey('settings-nav-workmode'),
                icon: isDev ? AlphaIcons.developerMode : AlphaIcons.chatBubble,
                title: isVi ? 'Chế độ làm việc' : 'Work Mode',
                subtitle: isDev ? 'Dev Mode' : 'Chat Mode',
                onTap: () => _selectCategory(6),
              ),
              hubTile(
                key: const ValueKey('settings-nav-account'),
                icon: AlphaIcons.account,
                title: isVi ? 'Tài khoản (Sắp ra mắt)' : 'Account (Coming Soon)',
                subtitle: isVi
                    ? 'Đồng bộ Zero-Knowledge E2EE ở bản sau.'
                    : 'Zero-Knowledge E2EE sync planned.',
                onTap: null,
              ),
            ]),
            const SizedBox(height: 14),
            groupCard([
              hubTile(
                key: const ValueKey('settings-nav-keys'),
                icon: AlphaIcons.key,
                title: 'API Keys',
                subtitle: isVi
                    ? 'Quản lý nhà cung cấp và 2 ngăn key'
                    : 'Manage providers and 2-slot keys',
                onTap: () => _selectCategory(0),
              ),
              hubTile(
                key: const ValueKey('settings-nav-ai'),
                icon: AlphaIcons.sparkles,
                title: 'AI & Memory',
                subtitle: isVi
                    ? 'Auto-Recall, Auto-Branch và Alpha AI'
                    : 'Auto-Recall, Auto-Branch, and Alpha AI',
                onTap: () => _selectCategory(1),
              ),
              if (isDev)
                hubTile(
                  key: const ValueKey('settings-nav-stats'),
                  icon: AlphaIcons.analytics,
                  title: isVi ? 'Thống kê model' : 'Model Analytics',
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(builder: (_) => const ModelStatsScreen()),
                  ),
                ),
              if (isDev)
                hubTile(
                  key: const ValueKey('settings-nav-api-bridge'),
                  icon: AlphaIcons.api,
                  title: isVi ? 'Cổng API cục bộ' : 'Local API Gateway',
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(builder: (_) => const ApiBridgeScreen()),
                  ),
                ),
            ]),
            const SizedBox(height: 14),
            groupCard([
              hubTile(
                key: const ValueKey('settings-nav-shortcuts'),
                icon: AlphaIcons.bolt,
                title: isVi ? 'Lệnh tắt' : 'Shortcuts',
                subtitle: isVi
                    ? 'Tùy chỉnh lệnh /prompt và phím tắt'
                    : 'Customize /prompt commands and hotkeys',
                onTap: () => _selectCategory(2),
              ),
              hubTile(
                key: const ValueKey('settings-nav-assistant'),
                icon: AlphaIcons.voice,
                title: isVi
                    ? 'Bong bóng chat & gọi trợ lý'
                    : 'Bubble & Wake Word',
                subtitle: _wakeWordPhrase,
                onTap: () => _selectCategory(5),
              ),
            ]),
            const SizedBox(height: 14),
            groupCard([
              hubTile(
                key: const ValueKey('settings-nav-theme'),
                icon: AlphaIcons.palette,
                title: isVi ? 'Giao diện' : 'Theme',
                subtitle: isVi
                    ? 'Màu sắc, 4 mùa, bộ icon, cỡ chữ và ngôn ngữ'
                    : 'Colors, seasonal, icons, text size, and language',
                onTap: () => _selectCategory(3),
              ),
              hubTile(
                key: const ValueKey('settings-nav-policies'),
                icon: AlphaIcons.policy,
                title: isVi
                    ? 'Chính sách & mã nguồn'
                    : 'Policies & Source Code',
                subtitle: isVi
                    ? 'Quyền riêng tư, điều khoản và giấy phép'
                    : 'Privacy, terms, and license',
                onTap: () => _selectCategory(4),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  String _detailTitle(AppLocalizations l10n, bool isVi) =>
      switch (_activeCategoryIndex) {
        0 => l10n.apiKeysAndProviders,
        1 => isVi ? 'AI & bộ nhớ' : 'AI & Memory',
        2 => isVi ? 'Lệnh tắt' : 'Shortcuts',
        3 => isVi ? 'Giao diện' : 'Theme',
        5 => isVi ? 'Bong bóng chat & gọi trợ lý' : 'Bubble & Wake Word',
        6 => isVi ? 'Chế độ làm việc' : 'Work Mode',
        _ => isVi ? 'Chính sách & mã nguồn' : 'Policies & Source Code',
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isWide = MediaQuery.sizeOf(context).width >= 820;
    final colors = Theme.of(context).colorScheme;

    return PopScope(
      canPop: widget.embedded,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_showingDetail && widget.initialCategoryIndex == null) {
          _returnToHub();
          return;
        }
        Navigator.of(context).pop(_settingsChanged);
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

          final showBack = _showingDetail || widget.embedded;

          return Scaffold(
            key: widget.embedded ? const ValueKey('embedded-settings-pane') : null,
            appBar: AppBar(
              leading: showBack
                  ? IconButton(
                      key: const ValueKey('settings-back-btn'),
                      tooltip: _showingDetail
                          ? (isVi ? 'Danh sách cài đặt' : 'All Settings')
                          : (isVi ? 'Quay lại trò chuyện' : 'Back to Chat'),
                      icon: const AlphaIcon(AlphaIcons.back),
                      onPressed: () {
                        if (_showingDetail &&
                            widget.initialCategoryIndex == null) {
                          _returnToHub();
                        } else if (widget.onClose != null) {
                          widget.onClose!();
                        } else {
                          Navigator.of(context).pop(_settingsChanged);
                        }
                      },
                    )
                  : null,
              title: Text(
                (_showingDetail && !isWide)
                    ? _detailTitle(l10n, isVi)
                    : l10n.settings,
              ),
            ),
            body: _loading
                ? const Center(child: CircularProgressIndicator())
                : SafeArea(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      switchInCurve: Curves.easeOutCubic,
                      child: !_showingDetail
                          ? _buildGroupedHubMenu(isVi: isVi, colors: colors)
                          : (isWide
                                ? Row(
                                    key: const ValueKey('settings-split-detail'),
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Material(
                                        color: colors.surfaceContainerLow,
                                        child: Container(
                                          width: 264,
                                          decoration: BoxDecoration(
                                            border: Border(
                                              right: BorderSide(
                                                color: Theme.of(context)
                                                    .dividerColor,
                                              ),
                                            ),
                                          ),
                                          child: _buildVerticalMenuList(
                                            isVi: isVi,
                                            isWide: true,
                                            colors: colors,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.topCenter,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth:
                                                  AppBreakpoints.settingsMaxWidth,
                                            ),
                                            child: detailPane,
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : KeyedSubtree(
                                    key: const ValueKey('settings-mobile-detail'),
                                    child: detailPane,
                                  )),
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

  @override
  void initState() {
    super.initState();
    ShortcutCaptureGuard.isCapturing = true;
  }

  @override
  void dispose() {
    ShortcutCaptureGuard.isCapturing = false;
    super.dispose();
  }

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
