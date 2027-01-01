import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../core/app_dependencies.dart';
import '../core/app_policies.dart';
import '../core/app_version.dart';
import '../core/constants.dart';
import '../core/locale_manager.dart';
import '../core/responsive.dart';
import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/ai_generation_config.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import '../services/api_key_pool_service.dart';
import '../services/app_command_palette.dart';
import '../services/custom_shortcuts_service.dart';
import '../services/floating_bubble_controller.dart';
import '../services/internal_plugin_service.dart';
import '../services/keyboard_shortcuts_service.dart';
import '../services/model_discovery_service.dart';
import '../services/settings_service.dart';
import '../services/wake_word_service.dart';
import '../widgets/alpha_icons.dart';
import '../widgets/alpha_motion.dart';
import '../widgets/alpha_signature_icons.dart';
import '../widgets/api_key_dialogs.dart';
import '../widgets/api_key_guide_sheet.dart';
import 'api_bridge_screen.dart';
import 'model_stats_screen.dart';
import 'skills_hub_screen.dart';
import 'storage_screen.dart';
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
  bool _showCustomFontScale = false;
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

    if (!kIsWeb) {
      final size = await localAi.getActiveModelSizeBytes();
      if (mounted && reqId == _loadSeq) {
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
    _themeManager.clearPreviewTheme();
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
                ? 'Đã chuyển 1 API Key Paid sang API Key.'
                : 'Moved 1 API Key Paid to API Key.',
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

  String _themeName(AppLocalizations l10n, AppThemeMode mode) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return switch (mode) {
      AppThemeMode.system => l10n.systemMode,
      AppThemeMode.light => l10n.lightMode,
      AppThemeMode.dark => l10n.darkMode,
      AppThemeMode.gray => l10n.grayMode,
      AppThemeMode.seasonal =>
        '${isVi ? "Theo mùa" : "Seasonal"} (${_themeManager.activeSeason().label(isVi: isVi)})',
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

  Widget _buildThemeCard(AppThemeMode activeMode) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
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
            _SwipeThemeCard(
              themeManager: _themeManager,
              savedMode: activeMode,
              isVi: isVi,
              labelFor: (mode) => _themeName(l10n, mode),
              paletteFor: (mode) => _paletteFor(mode, platformBrightness),
              onSaved: () {
                if (mounted) setState(() => _settingsChanged = true);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppearanceOptions() {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return _surface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: _themeManager.seasonalEffectsEnabled,
              builder: (context, enabled, _) => SwitchListTile(
                key: const ValueKey('settings-seasonal-effects-switch'),
                contentPadding: EdgeInsets.zero,
                secondary: const AlphaIcon(AlphaIcons.sparkles, size: 20),
                title: Text(
                  isVi ? 'Hiệu ứng nền' : 'Ambient effects',
                ),
                subtitle: Text(
                  isVi ? 'Áp dụng cho mọi giao diện.' : 'Applies to all themes.',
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
                  (AppIconPack.alpha, 'Alpha'),
                  (
                    AppIconPack.defaultFlutter,
                    isVi ? 'Cơ bản' : 'Basic',
                  ),
                  (
                    AppIconPack.seasonal,
                    '${isVi ? "Theo mùa" : "Seasonal"} (${currentSeason.label(isVi: isVi)})',
                  ),
                  (AppIconPack.minimal, isVi ? 'Tối giản' : 'Minimal'),
                ];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isVi ? 'Bộ biểu tượng' : 'Icon Pack',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    KeyedSubtree(
                      key: const ValueKey('settings-icon-pack-dropdown'),
                      child: DropdownButtonFormField<AppIconPack>(
                        key: ValueKey(activePack),
                        initialValue: activePack,
                        isExpanded: true,
                        borderRadius: BorderRadius.circular(14),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          filled: true,
                          fillColor: colors.surfaceContainerLow,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: colors.outlineVariant),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: colors.outlineVariant),
                          ),
                        ),
                        icon: const AlphaIcon(AlphaIcons.expandMore, size: 18),
                        items: [
                          for (final (pack, label) in packs)
                            DropdownMenuItem<AppIconPack>(
                              value: pack,
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (pack) {
                          if (pack != null) {
                            _themeManager.setIconPack(pack);
                          }
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
            const Divider(height: 24),
            ValueListenableBuilder<double>(
              valueListenable: _themeManager.fontScale,
              builder: (context, scale, _) {
                final clamped = scale.clamp(
                  ThemeManager.minFontScale,
                  ThemeManager.maxFontScale,
                );
                const small = ThemeManager.smallFontScale;
                const standard = ThemeManager.standardFontScale;
                const large = ThemeManager.largeFontScale;
                double? matchedPreset;
                if ((clamped - small).abs() < 0.005) {
                  matchedPreset = small;
                } else if ((clamped - standard).abs() < 0.005) {
                  matchedPreset = standard;
                } else if ((clamped - large).abs() < 0.005) {
                  matchedPreset = large;
                }
                final pct = (clamped * 100).round();
                final showSlider = _showCustomFontScale || matchedPreset == null;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isVi ? 'Cỡ chữ hiển thị' : 'Text Size',
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        TextButton.icon(
                          key: const ValueKey('settings-font-custom-btn'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () {
                            setState(
                              () =>
                                  _showCustomFontScale = !_showCustomFontScale,
                            );
                          },
                          icon: AlphaIcon(
                            showSlider ? AlphaIcons.check : AlphaIcons.controls,
                            size: 15,
                          ),
                          label: Text(
                            isVi ? 'Tùy chỉnh ($pct%)' : 'Custom ($pct%)',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<double>(
                      showSelectedIcon: false,
                      emptySelectionAllowed: true,
                      segments: [
                        ButtonSegment(
                          value: small,
                          label: Text(isVi ? 'Nhỏ' : 'Small'),
                        ),
                        ButtonSegment(
                          value: standard,
                          label: Text(isVi ? 'Tiêu chuẩn' : 'Standard'),
                        ),
                        ButtonSegment(
                          value: large,
                          label: Text(isVi ? 'Lớn' : 'Large'),
                        ),
                      ],
                      selected: matchedPreset != null ? {matchedPreset} : {},
                      onSelectionChanged: (sel) {
                        if (sel.isEmpty) return;
                        _themeManager.setFontScale(sel.first);
                        setState(() => _settingsChanged = true);
                      },
                    ),
                    if (showSlider) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          IconButton(
                            key: const ValueKey('settings-font-minus-btn'),
                            visualDensity: VisualDensity.compact,
                            onPressed: clamped <= ThemeManager.minFontScale
                                ? null
                                : () {
                                    _themeManager.setFontScale(clamped - 0.02);
                                    setState(() => _settingsChanged = true);
                                  },
                            icon: const Text(
                              '−',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              key: const ValueKey('settings-font-slider'),
                              value: clamped,
                              min: ThemeManager.minFontScale,
                              max: ThemeManager.maxFontScale,
                              divisions: 25,
                              label: '$pct%',
                              onChanged: (value) {
                                _themeManager.setFontScale(value);
                                setState(() => _settingsChanged = true);
                              },
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('settings-font-plus-btn'),
                            visualDensity: VisualDensity.compact,
                            onPressed: clamped >= ThemeManager.maxFontScale
                                ? null
                                : () {
                                    _themeManager.setFontScale(clamped + 0.02);
                                    setState(() => _settingsChanged = true);
                                  },
                            icon: const Text(
                              '+',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${(ThemeManager.minFontScale * 100).round()}%',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            '$pct%',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                            ),
                          ),
                          Text(
                            '${(ThemeManager.maxFontScale * 100).round()}%',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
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
                          fontSize: 14.0 * clamped,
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
                  'API Key: ${slot1Items.length} • Paid: ${slot2Items.length}',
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
                    'API Key',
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
                  label: Text(isVi ? 'Thêm' : 'Add'),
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
                    'API Key Paid',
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
                                    ? 'Cần thêm API Key trước.'
                                    : 'Add an API Key first.',
                              ),
                            ),
                          );
                        },
                  icon: AlphaIcon(
                    hasSlot1 ? AlphaIcons.shieldCheck : AlphaIcons.lock,
                    size: 15,
                  ),
                  label: Text(isVi ? 'Thêm' : 'Add'),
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
                  title: Text(isVi ? 'Tự gợi nhớ' : 'Auto-Recall'),
                  subtitle: Text(
                    isVi ? 'Nạp ngữ cảnh khi gửi.' : 'Attach context on send.',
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
                  title: Text(isVi ? 'Tự tạo nhánh' : 'Auto-Branch'),
                  subtitle: Text(
                    isVi ? 'Giữ bản cũ khi sửa.' : 'Keep old prompt versions.',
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
                  isVi ? 'Chế độ' : 'Mode',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(isVi ? 'Gợi nhớ' : 'Recall'),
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
                      label: Text(isVi ? 'Nhánh' : 'Branch'),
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
                      label: const Text('A/B'),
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
                        ? 'Cập nhật trực tiếp + nạp ngữ cảnh.'
                        : 'Update in place + recall context.',
                    (true, false) => isVi
                        ? 'Tách nhánh, giữ bản cũ.'
                        : 'Fork sibling branch, keep history.',
                    (true, true) => isVi
                        ? 'Tách nhánh + nạp ngữ cảnh.'
                        : 'Fork branch + recall context.',
                    (false, false) => isVi
                        ? 'Gửi trực tiếp.'
                        : 'Direct send.',
                  },
                  style: theme.textTheme.bodySmall,
                ),
                if (_workMode == WorkMode.dev) ...[
                  const Divider(height: 20),
                  Text(
                    isVi ? 'Ưu tiên key' : 'Key Tier Routing',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<KeyTierPreference>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: KeyTierPreference.autoBySensitivity,
                        label: Text(isVi ? 'Tự động' : 'Auto'),
                      ),
                      ButtonSegment(
                        value: KeyTierPreference.preferGeneralFree,
                        label: const Text('API Key'),
                      ),
                      ButtonSegment(
                        value: KeyTierPreference.preferPaid,
                        label: const Text('API Key Paid'),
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
                          ? 'Thường → API Key • Nhạy cảm → Paid.'
                          : 'Normal → API Key • Sensitive → Paid.',
                    KeyTierPreference.preferGeneralFree =>
                      isVi ? 'Ưu tiên API Key.' : 'Prefer API Key.',
                    KeyTierPreference.preferPaid =>
                      isVi ? 'Ưu tiên API Key Paid.' : 'Prefer API Key Paid.',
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
                        '${LocalAiConstants.modelName} (Local)',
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
                      ? (isVi ? 'Không hỗ trợ trên Web.' : 'Unavailable on Web.')
                      : localAi.activeModelName,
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
                        label: Text(isVi ? 'Xuất' : 'Export'),
                      ),
                      FilledButton.tonalIcon(
                        key: const ValueKey('local-model-import-btn'),
                        onPressed: _localModelBusy ? null : _importLocalModel,
                        icon: const AlphaIcon(AlphaIcons.fileUpload, size: 17),
                        label: Text(isVi ? 'Nhập' : 'Import'),
                      ),
                      if (localAi.isUsingCustomModel)
                        TextButton.icon(
                          key: const ValueKey('local-model-reset-btn'),
                          onPressed: _localModelBusy ? null : _resetLocalModel,
                          icon: const AlphaIcon(AlphaIcons.restore, size: 17),
                          label: Text(isVi ? 'Mặc định' : 'Reset'),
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
          child: ListTile(
            key: const ValueKey('settings-open-memory-storage-tile'),
            leading: const AlphaIcon(AlphaIcons.memory, size: 19),
            title: Text(isVi ? 'Hồ sơ & trí nhớ' : 'Profile & Memory'),
            subtitle: Text(
              isVi ? 'Lưu trữ → Trò chuyện' : 'Storage → Chats',
              style: theme.textTheme.bodySmall,
            ),
            trailing: const AlphaIcon(AlphaIcons.chevronRight, size: 18),
            onTap: () {
              if (widget.onOpenStorage != null) {
                widget.onOpenStorage!(2);
              } else {
                Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const StorageScreen(initialTabIndex: 2),
                  ),
                );
              }
            },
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
                      ? 'Alpha công khai mã nguồn theo giấy phép Source-Available (Non-Commercial Research & Security Audit License v1.1) tại github.com/ngkyann/Alpha để kiểm chứng tính an toàn và học hỏi cá nhân; nghiêm cấm thương mại hoặc phân phối lại. Toàn bộ API key, lịch sử trò chuyện, bộ nhớ AI và thống kê P/P được lưu cục bộ 100% trên thiết bị.'
                      : 'Alpha is published under a strict Source-Available (Non-Commercial Research & Security Audit License v1.1) at github.com/ngkyann/Alpha for security auditing and personal learning; commercial use and redistribution are prohibited. All API keys, chat logs, AI memories, and telemetry reside 100% locally on your device.',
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
                      ? 'Cấu hình trong Module → Plugins.'
                      : 'Manage in Module → Plugins.',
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
    final colors = Theme.of(context).colorScheme;
    String languageName(String code) =>
        code == 'vi' ? l10n.vietnamese : l10n.english;

    return _surface(
      child: ListTile(
        leading: const AlphaIcon(AlphaIcons.language),
        title: Text(l10n.language),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: const ValueKey('settings-language-dropdown'),
              value: locale.languageCode,
              isDense: true,
              borderRadius: BorderRadius.circular(12),
              icon: const AlphaIcon(AlphaIcons.expandMore, size: 18),
              items: AppLocalizations.supportedLocales
                  .map(
                    (item) => DropdownMenuItem<String>(
                      value: item.languageCode,
                      child: Text(languageName(item.languageCode)),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (code) async {
                if (code == null || code == locale.languageCode) return;
                await _localeManager.setLocale(Locale(code));
                if (!mounted) return;
                setState(() => _settingsChanged = true);
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _themeManager.clearPreviewTheme();
    AppSettingsEvents.revision.removeListener(_onExternalSettingsChanged);
    _wakeWordController.dispose();
    _hubScrollController.dispose();
    super.dispose();
  }

  Widget _buildBubbleAndWakeWordSection(bool isVi) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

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
                    isVi ? 'Bong bóng chat' : 'Chat Bubble',
                  ),
                  subtitle: Text(
                    isVi
                        ? 'Tự ẩn khi vào app • Giữ 5s để tắt.'
                        : 'Hides in-app • Hold 5s to disable.',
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
                                  ? 'Cần cấp quyền hiển thị trên ứng dụng khác.'
                                  : 'Grant overlay permission first.',
                            ),
                          ),
                        );
                        return;
                      }
                      await _service.saveBubbleEnabled(true);
                      FloatingBubbleController.instance.setConversationContext(
                        conversationId: null,
                        isTemporaryChat: true,
                        title: isVi ? 'Chat tạm (24h)' : 'Temp Chat (24h)',
                      );
                      FloatingBubbleController.instance.configure(
                        enabled: true,
                        autoTuckSeconds: _bubbleAutoTuckSeconds,
                      );
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isVi
                                  ? 'Đã bật — tự hiện khi thoát app.'
                                  : 'Enabled — shows when leaving app.',
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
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
                        isVi ? 'Quyền hiển thị nổi' : 'Overlay permission',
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
                    isVi ? 'Khẩu lệnh' : 'Wake Word',
                  ),
                  subtitle: Text(
                    isVi
                        ? 'Tiếng Anh • mặc định tắt.'
                        : 'English only • off by default.',
                    style: theme.textTheme.bodySmall,
                  ),
                  onChanged: (value) async {
                    if (value) {
                      final perm = await WakeWordService.requestMicPermission();
                      if (perm == MicPermissionResult.denied ||
                          perm == MicPermissionResult.permanentlyDenied) {
                        if (perm == MicPermissionResult.permanentlyDenied) {
                          await WakeWordService.openMicPermissionSettings();
                        }
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isVi
                                  ? 'Cần cấp quyền micro.'
                                  : 'Grant mic permission.',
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
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _wakeWordController,
                  builder: (context, value, _) {
                    final phraseValid = SettingsService.isValidWakeWordPhrase(
                      value.text,
                    );
                    return TextField(
                      controller: _wakeWordController,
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
                    );
                  },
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
    final colors = theme.colorScheme;
    final rows = <(String, bool, bool)>[
      // Core features available in both modes
      (isVi ? 'Chat, ảnh & tệp' : 'Chat, images & files', true, true),
      (isVi ? 'Lệnh /, nhánh & A/B' : '/ commands, branch & A/B', true, true),
      (
        isVi ? 'Chat tạm 24h & nén ngữ cảnh' : 'Temp chat 24h & compress',
        true,
        true,
      ),
      (isVi ? 'AI Local ngoại tuyến' : 'Offline Local AI', true, true),
      (
        isVi ? 'Tự gợi nhớ & hồ sơ cá nhân' : 'Auto-Recall & Profile',
        true,
        true,
      ),
      (isVi ? 'Bong bóng chat & khẩu lệnh' : 'Bubble & voice wake', true, true),
      (
        isVi ? 'Module (Skills, Link)' : 'Module (Skills, Link)',
        true,
        true,
      ),
      (
        isVi ? 'Lưu trữ & sao lưu .alpha.zip' : 'Storage & .alpha.zip backup',
        true,
        true,
      ),
      // Power features unlocked in Advance Mode
      (isVi ? 'Thống kê model' : 'Model Analytics', false, true),
      (isVi ? 'Cổng API cục bộ' : 'Local API Gateway', false, true),
      (isVi ? 'Gợi ý thẻ ATL ([)' : 'ATL tag popup ([)', false, true),
      (isVi ? 'Điều phối API Key / Paid' : 'Key tier routing', false, true),
      (
        isVi ? 'Xuất / nhập JSON hội thoại' : 'Export / import JSON',
        false,
        true,
      ),
      (isVi ? 'Thông số AI nâng cao' : 'Advanced AI tuning', false, true),
      (
        isVi ? 'Tốc độ nhả chữ tùy chỉnh' : 'Custom typing speed',
        false,
        true,
      ),
      (isVi ? 'Chi tiết lỗi kỹ thuật thô' : 'Raw technical errors', false, true),
    ];
    final isDev = _workMode == WorkMode.dev;

    Widget mark(bool supported, {required bool activeCol}) {
      if (!supported) {
        return Center(
          child: Text(
            '-',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant.withValues(alpha: 0.65),
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }
      return Center(
        child: AlphaIcon(
          AlphaIcons.check,
          size: 16,
          color: activeCol ? colors.primary : colors.onSurface,
        ),
      );
    }

    return _surface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<WorkMode>(
              key: const ValueKey('settings-work-mode-segmented'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: WorkMode.chat,
                  icon: AlphaSignatureIcon.chatBubble(size: 17),
                  label: Text('Standard'),
                ),
                ButtonSegment(
                  value: WorkMode.dev,
                  icon: AlphaIcon(AlphaIcons.developerMode, size: 17),
                  label: Text('Advance'),
                ),
              ],
              selected: {_workMode},
              onSelectionChanged: (sel) => _setWorkMode(sel.first),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isVi ? 'Tính năng' : 'Feature',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(
                  width: 74,
                  child: Text(
                    'Standard',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: !isDev ? colors.primary : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(
                  width: 68,
                  child: Text(
                    'Advance',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isDev ? colors.primary : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 12),
            for (var i = 0; i < rows.length; i++) ...[
              if (i == 8) const Divider(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        rows[i].$1,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 74,
                      child: mark(rows[i].$2, activeCol: !isDev),
                    ),
                    SizedBox(
                      width: 68,
                      child: mark(rows[i].$3, activeCol: isDev),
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
            'AI',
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
          _buildThemeCard(mode),
          const SizedBox(height: 12),
          _buildLanguage(Localizations.localeOf(context)),
          const SizedBox(height: 12),
          _buildAppearanceOptions(),
        ],
      ),
      5 => Column(
        key: const ValueKey('settings-cat-assistant'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(
            isVi ? 'Bong bóng & khẩu lệnh' : 'Bubble & Voice',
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
            isVi ? 'Chính sách' : 'Policies',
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
      required Color accent,
      bool selected = false,
      bool showChevron = false,
      VoidCallback? onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _AnimatedSettingsHubTile(
            key: key,
            icon: icon,
            title: title,
            subtitle: subtitle,
            accent: accent,
            selected: isWide && selected,
            compact: isWide,
            showChevron: showChevron || (!isWide && onTap != null),
            onTap: onTap,
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(isWide ? 10 : 14, 14, isWide ? 10 : 14, 24),
      children: [
        // 1. Work Mode
        navTile(
          key: const ValueKey('settings-nav-workmode'),
          icon: isDev ? AlphaIcons.developerMode : AlphaIcons.chatBubble,
          title: isVi ? 'Chế độ làm việc' : 'Work Mode',
          subtitle: isDev ? 'Advance Mode' : 'Standard Mode',
          accent: colors.primary,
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
          accent: colors.onSurfaceVariant,
          onTap: null,
        ),
        const Divider(height: 16),
        // 3. API Keys
        navTile(
          key: const ValueKey('settings-nav-keys'),
          icon: AlphaIcons.key,
          title: 'API Keys',
          subtitle: isVi
              ? 'Nhà cung cấp và API Key'
              : 'Providers and API keys',
          accent: colors.primary,
          selected: _activeCategoryIndex == 0,
          onTap: () => _selectCategory(0),
        ),
        // 4. AI
        navTile(
          key: const ValueKey('settings-nav-ai'),
          icon: AlphaIcons.sparkles,
          title: 'AI',
          subtitle: isVi
              ? 'Tự gợi nhớ, tự tạo nhánh và Alpha AI'
              : 'Auto-Recall, Auto-Branch, and Alpha AI',
          accent: colors.primary,
          selected: _activeCategoryIndex == 1,
          onTap: () => _selectCategory(1),
        ),
        // 5. Model Analytics (Advance Mode only)
        if (isDev)
          navTile(
            key: const ValueKey('settings-nav-stats'),
            icon: AlphaIcons.analytics,
            title: isVi ? 'Thống kê model' : 'Model Analytics',
            accent: colors.primary,
            showChevron: true,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const ModelStatsScreen()),
            ),
          ),
        // 6. Local API Gateway (Advance Mode only)
        if (isDev)
          navTile(
            key: const ValueKey('settings-nav-api-bridge'),
            icon: AlphaIcons.api,
            title: isVi ? 'Cổng API cục bộ' : 'Local API Gateway',
            accent: colors.primary,
            showChevron: true,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const ApiBridgeScreen()),
            ),
          ),
        const Divider(height: 16),
        // 7. Shortcuts
        navTile(
          key: const ValueKey('settings-nav-shortcuts'),
          icon: AlphaIcons.bolt,
          title: isVi ? 'Lệnh tắt' : 'Shortcuts',
          subtitle: isVi ? 'Lệnh /prompt và phím tắt' : '/prompt and hotkeys',
          accent: colors.primary,
          selected: _activeCategoryIndex == 2,
          onTap: () => _selectCategory(2),
        ),
        // 8. Bubble & Voice
        navTile(
          key: const ValueKey('settings-nav-assistant'),
          icon: AlphaIcons.voice,
          title: isVi ? 'Bong bóng & khẩu lệnh' : 'Bubble & Voice',
          subtitle: _wakeWordPhrase,
          accent: colors.primary,
          selected: _activeCategoryIndex == 5,
          onTap: () => _selectCategory(5),
        ),
        const Divider(height: 16),
        // 9. Theme
        navTile(
          key: const ValueKey('settings-nav-theme'),
          icon: AlphaIcons.palette,
          title: isVi ? 'Giao diện' : 'Theme',
          subtitle: isVi
              ? 'Màu, mùa, icon, chữ, ngôn ngữ'
              : 'Colors, season, icons, font, language',
          accent: colors.primary,
          selected: _activeCategoryIndex == 3,
          onTap: () => _selectCategory(3),
        ),
        // 10. Policies
        navTile(
          key: const ValueKey('settings-nav-policies'),
          icon: AlphaIcons.policy,
          title: isVi ? 'Chính sách' : 'Policies',
          subtitle: isVi
              ? 'Riêng tư, điều khoản, giấy phép'
              : 'Privacy, terms, license',
          accent: colors.primary,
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
      Color? accent,
      VoidCallback? onTap,
    }) {
      return _AnimatedSettingsHubTile(
        key: key,
        icon: icon,
        title: title,
        subtitle: subtitle,
        accent: accent ?? colors.primary,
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
            AlphaReveal(
              duration: AlphaMotion.normal,
              beginOffset: const Offset(0, 0.04),
              child: groupCard([
                hubTile(
                  key: const ValueKey('settings-nav-workmode'),
                  icon: isDev ? AlphaIcons.developerMode : AlphaIcons.chatBubble,
                  title: isVi ? 'Chế độ làm việc' : 'Work Mode',
                  subtitle: isDev ? 'Advance Mode' : 'Standard Mode',
                  accent: colors.primary,
                  onTap: () => _selectCategory(6),
                ),
                hubTile(
                  key: const ValueKey('settings-nav-account'),
                  icon: AlphaIcons.account,
                  title: isVi ? 'Tài khoản (Sắp ra mắt)' : 'Account (Coming Soon)',
                  subtitle: isVi
                      ? 'Đồng bộ Zero-Knowledge E2EE ở bản sau.'
                      : 'Zero-Knowledge E2EE sync planned.',
                  accent: colors.onSurfaceVariant,
                  onTap: null,
                ),
              ]),
            ),
            const SizedBox(height: 14),
            AlphaReveal(
              duration: const Duration(milliseconds: 280),
              beginOffset: const Offset(0, 0.055),
              child: groupCard([
                hubTile(
                  key: const ValueKey('settings-nav-keys'),
                  icon: AlphaIcons.key,
                  title: 'API Keys',
                  subtitle: isVi
                      ? 'Nhà cung cấp và API Key'
                      : 'Providers and API keys',
                  accent: colors.primary,
                  onTap: () => _selectCategory(0),
                ),
                hubTile(
                  key: const ValueKey('settings-nav-ai'),
                  icon: AlphaIcons.sparkles,
                  title: 'AI',
                  subtitle: isVi
                      ? 'Tự gợi nhớ, tự tạo nhánh và Alpha AI'
                      : 'Auto-Recall, Auto-Branch, and Alpha AI',
                  accent: colors.primary,
                  onTap: () => _selectCategory(1),
                ),
                if (isDev)
                  hubTile(
                    key: const ValueKey('settings-nav-stats'),
                    icon: AlphaIcons.analytics,
                    title: isVi ? 'Thống kê model' : 'Model Analytics',
                    accent: colors.primary,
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
                    accent: colors.primary,
                    onTap: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(builder: (_) => const ApiBridgeScreen()),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            AlphaReveal(
              duration: const Duration(milliseconds: 320),
              beginOffset: const Offset(0, 0.07),
              child: groupCard([
                hubTile(
                  key: const ValueKey('settings-nav-shortcuts'),
                  icon: AlphaIcons.bolt,
                  title: isVi ? 'Lệnh tắt' : 'Shortcuts',
                  subtitle: isVi
                      ? 'Lệnh /prompt và phím tắt'
                      : '/prompt and hotkeys',
                  accent: colors.primary,
                  onTap: () => _selectCategory(2),
                ),
                hubTile(
                  key: const ValueKey('settings-nav-assistant'),
                  icon: AlphaIcons.voice,
                  title: isVi ? 'Bong bóng & khẩu lệnh' : 'Bubble & Voice',
                  subtitle: _wakeWordPhrase,
                  accent: colors.primary,
                  onTap: () => _selectCategory(5),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            AlphaReveal(
              duration: const Duration(milliseconds: 360),
              beginOffset: const Offset(0, 0.085),
              child: groupCard([
                hubTile(
                  key: const ValueKey('settings-nav-theme'),
                  icon: AlphaIcons.palette,
                  title: isVi ? 'Giao diện' : 'Theme',
                  subtitle: isVi
                      ? 'Màu, mùa, icon, chữ, ngôn ngữ'
                      : 'Colors, season, icons, font, language',
                  accent: colors.primary,
                  onTap: () => _selectCategory(3),
                ),
                hubTile(
                  key: const ValueKey('settings-nav-policies'),
                  icon: AlphaIcons.policy,
                  title: isVi ? 'Chính sách' : 'Policies',
                  subtitle: isVi
                      ? 'Riêng tư, điều khoản, giấy phép'
                      : 'Privacy, terms, license',
                  accent: colors.primary,
                  onTap: () => _selectCategory(4),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  String _detailTitle(AppLocalizations l10n, bool isVi) =>
      switch (_activeCategoryIndex) {
        0 => l10n.apiKeysAndProviders,
        1 => 'AI',
        2 => isVi ? 'Lệnh tắt' : 'Shortcuts',
        3 => isVi ? 'Giao diện' : 'Theme',
        5 => isVi ? 'Bong bóng & khẩu lệnh' : 'Bubble & Voice',
        6 => isVi ? 'Chế độ làm việc' : 'Work Mode',
        _ => isVi ? 'Chính sách' : 'Policies',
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
          final activeSectionWidget = _buildActiveCategorySection(
            _activeCategoryIndex,
            mode,
            l10n,
            isVi,
          );
          final detailPane = SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isWide ? 28 : 14,
              isWide ? 20 : 12,
              isWide ? 28 : 14,
              32,
            ),
            child: AnimatedSwitcher(
              duration: AlphaMotion.effective(context, AlphaMotion.normal),
              switchInCurve: AlphaMotion.easeOut,
              switchOutCurve: AlphaMotion.easeIn,
              transitionBuilder: (child, animation) =>
                  buildAlphaDirectionalSlide(
                    child: child,
                    animation: animation,
                    incomingKey: activeSectionWidget.key ?? const ValueKey('sec'),
                    forward: true,
                    enterDistance: 0.08,
                    exitParallax: 0.05,
                  ),
              child: activeSectionWidget,
            ),
          );

          final showBack = _showingDetail || widget.embedded;
          final appBarTitle = (_showingDetail && !isWide)
              ? _detailTitle(l10n, isVi)
              : l10n.settings;
          final pageViewKey = !_showingDetail
              ? const ValueKey('settings-hub-view')
              : (isWide
                    ? const ValueKey('settings-split-detail')
                    : const ValueKey('settings-mobile-detail'));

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
              title: AnimatedSwitcher(
                duration: AlphaMotion.effective(context, AlphaMotion.fast),
                switchInCurve: AlphaMotion.easeOut,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.06, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Align(
                  key: ValueKey('settings-title-$appBarTitle'),
                  alignment: Alignment.centerLeft,
                  child: Text(appBarTitle),
                ),
              ),
            ),
            body: _loading
                ? const Center(child: CircularProgressIndicator())
                : SafeArea(
                    child: AnimatedSwitcher(
                      duration: AlphaMotion.effective(
                        context,
                        AlphaMotion.page,
                      ),
                      switchInCurve: AlphaMotion.easeOut,
                      switchOutCurve: AlphaMotion.easeIn,
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        fit: StackFit.expand,
                        children: [
                          ...previousChildren,
                          ?currentChild,
                        ],
                      ),
                      transitionBuilder: (child, animation) =>
                          buildAlphaDirectionalSlide(
                            child: child,
                            animation: animation,
                            incomingKey: pageViewKey,
                            forward: _showingDetail,
                          ),
                      child: !_showingDetail
                          ? KeyedSubtree(
                              key: pageViewKey,
                              child: _buildGroupedHubMenu(
                                isVi: isVi,
                                colors: colors,
                              ),
                            )
                          : (isWide
                                ? Row(
                                    key: pageViewKey,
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
                                    key: pageViewKey,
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

/// Interactive Settings navigation row shared identically by both the
/// Settings Hub (outside) and the split-pane side menu (inside).
///
/// Each icon plays its own distinct physics animation on hover, tap, and
/// active selection (not a single shared tilt).
class _AnimatedSettingsHubTile extends StatefulWidget {
  final AlphaGlyph icon;
  final String title;
  final String? subtitle;
  final Color accent;
  final bool selected;
  final bool compact;
  final bool showChevron;
  final VoidCallback? onTap;

  const _AnimatedSettingsHubTile({
    super.key,
    required this.icon,
    required this.title,
    required this.accent,
    this.subtitle,
    this.selected = false,
    this.compact = false,
    this.showChevron = true,
    this.onTap,
  });

  @override
  State<_AnimatedSettingsHubTile> createState() =>
      _AnimatedSettingsHubTileState();
}

class _AnimatedSettingsHubTileState extends State<_AnimatedSettingsHubTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void didUpdateWidget(covariant _AnimatedSettingsHubTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!disableAnim && widget.selected && !oldWidget.selected) {
      _anim.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _triggerIconMotion() {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!disableAnim && widget.onTap != null) {
      _anim.forward(from: 0.0);
    }
  }

  Widget _buildDistinctAnimatedIcon(Widget child, double t) {
    if (!_anim.isAnimating && t == 0.0) return child;
    final sin1 = math.sin(t * math.pi);
    final sin2 = math.sin(t * math.pi * 2);
    final sin3 = math.sin(t * math.pi * 3);

    return switch (widget.icon) {
      // API Keys: mechanical key-turn unlock (-36° -> +12° -> 0°).
      AlphaGlyph.freeKey => Transform.rotate(
        angle: -0.62 * sin1 + 0.18 * sin2,
        child: child,
      ),
      // AI: radiant star burst spin + expand.
      AlphaGlyph.sparkles => Transform.rotate(
        angle: Curves.easeOutBack.transform(t) * (math.pi / 2),
        child: Transform.scale(scale: 1.0 + 0.24 * sin1, child: child),
      ),
      // Model Analytics: rising bar-chart pulse anchored at bottom.
      AlphaGlyph.analytics => Transform.scale(
        alignment: Alignment.bottomCenter,
        scaleX: 1.0 - 0.05 * sin1,
        scaleY: 1.0 + 0.28 * sin1,
        child: child,
      ),
      // Local API Gateway: quick ping-pop bounce + subtle ring handled on badge.
      AlphaGlyph.api => Transform.scale(
        scale: 1.0 + 0.18 * sin2.abs(),
        child: child,
      ),
      // Shortcuts: electric double-zap rapid horizontal jitter.
      AlphaGlyph.bolt => Transform.translate(
        offset: Offset(sin3 * 2.8, -sin1 * 1.4),
        child: Transform.scale(scale: 1.0 + 0.14 * sin1, child: child),
      ),
      // Bubble & Voice: soundwave elastic stretch rhythm.
      AlphaGlyph.voice => Transform.scale(
        scaleX: 1.0 - 0.08 * sin2,
        scaleY: 1.0 + 0.30 * sin2.abs(),
        child: child,
      ),
      // Theme: smooth full 360° color-wheel spin.
      AlphaGlyph.palette => Transform.rotate(
        angle: Curves.easeOutCubic.transform(t) * math.pi * 2,
        child: child,
      ),
      // Policies: crisp upward document lift & settle.
      AlphaGlyph.policy => Transform.translate(
        offset: Offset(0, -sin1 * 4.2),
        child: child,
      ),
      // Work Mode (Standard / Advance): snappy horizontal nudge bounce.
      _ => Transform.translate(
        offset: Offset(sin2 * 3.0, 0),
        child: Transform.scale(scale: 1.0 + 0.12 * sin1, child: child),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final enabled = widget.onTap != null;
    final active = enabled && (_hovered || widget.selected);
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final badgeRadius = visual.iconBtnRadius.clamp(4.0, 12.0);
    final badgeSize = widget.compact ? 32.0 : 36.0;
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return MouseRegion(
      onEnter: (_) {
        setState(() => _hovered = true);
        _triggerIconMotion();
      },
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: AnimatedScale(
        scale: (_pressed && enabled) ? 0.985 : 1.0,
        duration: disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          color: widget.selected
              ? widget.accent.withValues(alpha: 0.12)
              : (active
                    ? widget.accent.withValues(alpha: 0.065)
                    : Colors.transparent),
          child: Material(
            color: Colors.transparent,
            clipBehavior: Clip.hardEdge,
            child: InkWell(
              onTap: enabled
                  ? () {
                      _triggerIconMotion();
                      widget.onTap?.call();
                    }
                  : null,
              onTapDown: (_) {
                if (enabled) setState(() => _pressed = true);
              },
              onTapUp: (_) {
                if (_pressed) setState(() => _pressed = false);
              },
              onTapCancel: () {
                if (_pressed) setState(() => _pressed = false);
              },
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? 10 : 16,
                  vertical: widget.compact ? 8 : 11,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: badgeSize,
                      height: badgeSize,
                      child: AnimatedBuilder(
                        animation: _anim,
                        builder: (context, _) {
                          final t = _anim.value;
                          final showPing =
                              widget.icon == AlphaGlyph.api &&
                              _anim.isAnimating &&
                              t > 0;
                          return Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              if (showPing)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      painter: _SettingsPingWavePainter(
                                        color: widget.accent,
                                        radius: badgeRadius,
                                        progress: t,
                                      ),
                                    ),
                                  ),
                                ),
                              AnimatedContainer(
                                duration: duration,
                                curve: Curves.easeOutCubic,
                                width: badgeSize,
                                height: badgeSize,
                                decoration: BoxDecoration(
                                  color: enabled
                                      ? widget.accent.withValues(
                                          alpha: active ? 0.22 : 0.12,
                                        )
                                      : colors.surfaceContainerHighest.withValues(
                                          alpha: 0.6,
                                        ),
                                  borderRadius: BorderRadius.circular(badgeRadius),
                                  boxShadow: active
                                      ? [
                                          BoxShadow(
                                            color: widget.accent.withValues(
                                              alpha: 0.24,
                                            ),
                                            blurRadius: 10,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: _buildDistinctAnimatedIcon(
                                  AlphaIcon(
                                    widget.icon,
                                    size: widget.compact ? 17 : 19,
                                    color: enabled
                                        ? widget.accent
                                        : colors.onSurfaceVariant,
                                  ),
                                  t,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    SizedBox(width: widget.compact ? 11 : 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: widget.compact ? 13.5 : 15,
                              fontWeight: widget.selected
                                  ? FontWeight.w700
                                  : (active ? FontWeight.w600 : FontWeight.w500),
                              color: widget.selected
                                  ? widget.accent
                                  : (enabled
                                        ? colors.onSurface
                                        : colors.onSurfaceVariant),
                            ),
                          ),
                          if (widget.subtitle != null) ...[
                            const SizedBox(height: 1),
                            Text(
                              widget.subtitle!,
                              maxLines: widget.compact ? 1 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (enabled && widget.showChevron)
                      AnimatedSlide(
                        offset: _hovered ? const Offset(0.22, 0) : Offset.zero,
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        child: AlphaIcon(
                          AlphaIcons.chevronRight,
                          size: 18,
                          color: _hovered
                              ? widget.accent
                              : colors.onSurfaceVariant,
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

/// Non-layout expanding ping wave painted strictly behind the icon badge;
/// clipped cleanly at the enclosing tile edge so it never shifts row text.
class _SettingsPingWavePainter extends CustomPainter {
  final Color color;
  final double radius;
  final double progress;

  const _SettingsPingWavePainter({
    required this.color,
    required this.radius,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(progress);
    final alpha = (1.0 - t) * 0.50;
    if (alpha <= 0.01) return;
    final spread = t * 28.0;
    final rect = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.5),
      width: size.width + spread,
      height: size.height + spread,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius + spread * 0.35)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (2.0 * (1.0 - t)).clamp(0.6, 2.0)
        ..color = color.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _SettingsPingWavePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.radius != radius;
}

/// Single-card swipeable theme selector:
/// - Shows one theme at a time.
/// - Swiping live-previews the theme temporarily without persisting.
/// - Tapping saves the currently displayed theme.
/// - Holding for 5 seconds resets & saves [AppThemeMode.system].
class _SwipeThemeCard extends StatefulWidget {
  final ThemeManager themeManager;
  final AppThemeMode savedMode;
  final bool isVi;
  final String Function(AppThemeMode mode) labelFor;
  final AppColorPalette Function(AppThemeMode mode) paletteFor;
  final VoidCallback onSaved;

  const _SwipeThemeCard({
    required this.themeManager,
    required this.savedMode,
    required this.isVi,
    required this.labelFor,
    required this.paletteFor,
    required this.onSaved,
  });

  @override
  State<_SwipeThemeCard> createState() => _SwipeThemeCardState();
}

class _SwipeThemeCardState extends State<_SwipeThemeCard>
    with SingleTickerProviderStateMixin {
  static const Duration _resetHoldDuration = Duration(seconds: 5);
  static const double _dragCancelSlop = 10.0;
  static const List<AppThemeMode> _modes = AppThemeMode.values;

  late final PageController _pageController;
  late final AnimationController _holdProgress;
  Timer? _holdTimer;
  Timer? _showBarDelayTimer;
  Offset? _pointerDownPos;
  bool _showHoldBar = false;
  static const int _virtualItemCount = 10000;
  static const int _virtualBasePage = 5000;
  bool _justResetToSystem = false;
  late int _virtualPage;
  late int _currentIndex;

  int _modeIndexForPage(int page) => page % _modes.length;

  int _nearestPageForModeIndex(int targetModeIndex) {
    final diff = targetModeIndex - _currentIndex;
    final len = _modes.length;
    var delta = diff;
    if (delta > len / 2) delta -= len;
    if (delta < -len / 2) delta += len;
    return _virtualPage + delta;
  }

  @override
  void initState() {
    super.initState();
    final initialMode = widget.themeManager.effectiveThemeMode;
    _currentIndex = _modes.indexOf(initialMode).clamp(0, _modes.length - 1);
    _virtualPage =
        _virtualBasePage - (_virtualBasePage % _modes.length) + _currentIndex;
    _pageController = PageController(initialPage: _virtualPage);
    _holdProgress = AnimationController(
      vsync: this,
      duration: _resetHoldDuration,
    );
  }

  @override
  void didUpdateWidget(covariant _SwipeThemeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.savedMode != widget.savedMode &&
        widget.themeManager.previewThemeMode.value == null) {
      final idx = _modes.indexOf(widget.savedMode);
      if (idx >= 0 && idx != _currentIndex && _pageController.hasClients) {
        final targetPage = _nearestPageForModeIndex(idx);
        _currentIndex = idx;
        _virtualPage = targetPage;
        _pageController.animateToPage(
          targetPage,
          duration: AlphaMotion.normal,
          curve: AlphaMotion.easeOut,
        );
      }
    }
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _showBarDelayTimer?.cancel();
    _showBarDelayTimer = null;
    _holdProgress
      ..stop()
      ..value = 0.0;
    if (_showHoldBar && mounted) {
      setState(() => _showHoldBar = false);
    }
  }

  void _startHold() {
    _cancelHold();
    _justResetToSystem = false;
    _showBarDelayTimer = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() => _showHoldBar = true);
      _holdProgress.forward(from: 0.04);
    });
    _holdTimer = Timer(_resetHoldDuration, () async {
      _justResetToSystem = true;
      _cancelHold();
      HapticFeedback.mediumImpact();
      await widget.themeManager.setTheme(AppThemeMode.system);
      widget.onSaved();
      final sysIdx = _modes.indexOf(AppThemeMode.system);
      if (mounted && _pageController.hasClients && sysIdx >= 0) {
        final targetPage = _nearestPageForModeIndex(sysIdx);
        setState(() {
          _currentIndex = sysIdx;
          _virtualPage = targetPage;
        });
        _pageController.animateToPage(
          targetPage,
          duration: AlphaMotion.normal,
          curve: AlphaMotion.easeOut,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(milliseconds: 1600),
            content: Text(
              widget.isVi
                  ? 'Đã đưa về theo hệ thống'
                  : 'Reset to system theme',
            ),
          ),
        );
    });
  }

  Future<void> _saveCurrent(AppThemeMode mode) async {
    if (_justResetToSystem) {
      _justResetToSystem = false;
      return;
    }
    _cancelHold();
    HapticFeedback.lightImpact();
    await widget.themeManager.setTheme(mode);
    widget.onSaved();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1200),
          content: Text(
            widget.isVi
                ? 'Đã lưu: ${widget.labelFor(mode)}'
                : 'Saved: ${widget.labelFor(mode)}',
          ),
        ),
      );
  }

  void _stepPage(int delta) {
    if (!_pageController.hasClients) return;
    _cancelHold();
    _pageController.animateToPage(
      _virtualPage + delta,
      duration: AlphaMotion.normal,
      curve: AlphaMotion.easeOut,
    );
  }

  @override
  void dispose() {
    _cancelHold();
    _holdProgress.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final activePreviewMode = _modes[_currentIndex];
    final isCurrentSaved = activePreviewMode == widget.savedMode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              key: const ValueKey('settings-theme-carousel'),
              height: 126,
              child: PageView.builder(
                controller: _pageController,
                itemCount: _virtualItemCount,
                onPageChanged: (page) {
                  _cancelHold();
                  final modeIdx = _modeIndexForPage(page);
                  final mode = _modes[modeIdx];
                  setState(() {
                    _virtualPage = page;
                    _currentIndex = modeIdx;
                  });
                  if (mode == widget.savedMode) {
                    widget.themeManager.clearPreviewTheme();
                  } else {
                    widget.themeManager.setPreviewTheme(mode);
                  }
                },
                itemBuilder: (context, page) {
                  final mode = _modes[_modeIndexForPage(page)];
                  final palette = widget.paletteFor(mode);
                  final visual = ThemeVisualStyle.forMode(mode);
                  final saved = mode == widget.savedMode;
                  final isSystem = mode == AppThemeMode.system;

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Listener(
                      onPointerDown: (e) {
                        _pointerDownPos = e.position;
                        _startHold();
                      },
                      onPointerMove: (e) {
                        final start = _pointerDownPos;
                        if (start != null &&
                            (e.position - start).distance > _dragCancelSlop) {
                          _cancelHold();
                        }
                      },
                      onPointerUp: (_) {
                        _pointerDownPos = null;
                        _cancelHold();
                      },
                      onPointerCancel: (_) {
                        _pointerDownPos = null;
                        _cancelHold();
                      },
                      child: Material(
                        key: ValueKey('settings-theme-card-${mode.name}'),
                        color: palette.background,
                        borderRadius: BorderRadius.circular(visual.cardRadius),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _saveCurrent(mode),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                visual.cardRadius,
                              ),
                              border: Border.all(
                                color: saved ? colors.primary : palette.outline,
                                width: saved ? visual.borderWidth + 0.8 : visual.borderWidth,
                              ),
                            ),
                            child: Stack(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 44,
                                    vertical: 14,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          if (isSystem)
                                            AlphaIcon(
                                              AlphaIcons.themeSystem,
                                              size: 20,
                                              color: palette.primary,
                                            )
                                          else ...[
                                            // Mini button-shape swatch mirroring the theme's true geometry.
                                            Container(
                                              width: 34,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: palette.primary,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      visual.buttonRadius,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Mini surface-card swatch mirroring corner radius & border.
                                            Container(
                                              width: 22,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: palette.surface,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      (visual.cardRadius * 0.35)
                                                          .clamp(2.0, 8.0),
                                                    ),
                                                border: Border.all(
                                                  color: palette.outline,
                                                  width: visual.borderWidth,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              width: 16,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: palette.surfaceVariant,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      (visual.inputRadius * 0.4)
                                                          .clamp(2.0, 8.0),
                                                    ),
                                                border: Border.all(
                                                  color: palette.outline,
                                                  width: visual.borderWidth,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        widget.labelFor(mode),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: palette.foreground,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                          letterSpacing:
                                              visual.titleLetterSpacing,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: saved
                                              ? colors.primary.withValues(
                                                  alpha: 0.16,
                                                )
                                              : palette.surface,
                                          borderRadius:
                                              BorderRadius.circular(
                                                visual.buttonRadius,
                                              ),
                                          border: Border.all(
                                            color: saved
                                                ? colors.primary
                                                : palette.outline,
                                            width: visual.borderWidth,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (saved) ...[
                                              AlphaIcon(
                                                AlphaIcons.checkCircle,
                                                size: 13,
                                                color: colors.primary,
                                              ),
                                              const SizedBox(width: 4),
                                            ],
                                            Text(
                                              saved
                                                  ? (widget.isVi
                                                        ? 'Đã lưu'
                                                        : 'Saved')
                                                  : (widget.isVi
                                                        ? 'Xem tạm'
                                                        : 'Preview'),
                                              style: TextStyle(
                                                color: saved
                                                    ? colors.primary
                                                    : palette.muted,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_showHoldBar)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: AnimatedBuilder(
                                      animation: _holdProgress,
                                      builder: (_, _) =>
                                          LinearProgressIndicator(
                                            minHeight: 3.5,
                                            value: _holdProgress.value,
                                            backgroundColor: Colors.transparent,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  colors.primary,
                                                ),
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              left: 4,
              child: IconButton(
                key: const ValueKey('settings-theme-prev-btn'),
                tooltip: widget.isVi ? 'Trước' : 'Previous',
                onPressed: () => _stepPage(-1),
                icon: AlphaIcon(
                  AlphaIcons.chevronLeft,
                  size: 20,
                  color: widget.paletteFor(activePreviewMode).foreground,
                ),
              ),
            ),
            Positioned(
              right: 4,
              child: IconButton(
                key: const ValueKey('settings-theme-next-btn'),
                tooltip: widget.isVi ? 'Sau' : 'Next',
                onPressed: () => _stepPage(1),
                icon: AlphaIcon(
                  AlphaIcons.chevronRight,
                  size: 20,
                  color: widget.paletteFor(activePreviewMode).foreground,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _modes.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _currentIndex ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _currentIndex
                      ? (isCurrentSaved
                            ? colors.primary
                            : colors.onSurfaceVariant)
                      : (_modes[i] == widget.savedMode
                            ? colors.primary.withValues(alpha: 0.45)
                            : colors.outlineVariant),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.isVi
              ? 'Vuốt xem · Chạm lưu · Giữ 5s hệ thống'
              : 'Swipe preview · Tap save · Hold 5s system',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
