import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/responsive.dart';
import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import '../services/ai_manager.dart';
import '../services/api_key_pool_service.dart';
import '../services/model_discovery_service.dart';
import 'alpha_icons.dart';
import 'alpha_motion.dart';
import 'alpha_signature_icons.dart';
import 'animated_nav_icons.dart';

class ModelSelectionResult {
  final AiMode mode;
  final RotationStrategy strategy;
  final KeyTierPreference tierPreference;
  final String? manualModel;
  final String? manualProviderId;

  const ModelSelectionResult({
    required this.mode,
    required this.strategy,
    this.tierPreference = KeyTierPreference.autoBySensitivity,
    this.manualModel,
    this.manualProviderId,
  });
}

enum _ModelCapabilityFilter { all, free, vision, reasoning }

/// Adaptive selector for AI mode, rotation strategy, and zero-token model discovery.
Future<ModelSelectionResult?> showModelSelectorHub(
  BuildContext context, {
  required AiMode currentMode,
  required RotationStrategy currentStrategy,
  KeyTierPreference currentTierPreference = KeyTierPreference.autoBySensitivity,
  required String? currentManualModel,
  required String? currentManualProviderId,
  required List<ApiKeyAccount> accounts,
  required List<AvailableAiModel> initialModels,
  required bool isLocalReady,
  required String? localInitError,
  required Future<List<AvailableAiModel>> Function({bool forceRefresh})
  onRefreshModels,
  required Future<ModelStatus> Function(
    ApiKeyAccount account,
    String modelName,
  )
  onTestSingleModel,
  Future<List<ApiKeyAccount>?> Function(String? providerId)?
  onRequestQuickAddKey,
}) {
  final isCompact = AppBreakpoints.isCompact(context);
  if (isCompact) {
    return showModalBottomSheet<ModelSelectionResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.9,
        child: _ModelSelectorContent(
          isBottomSheet: true,
          currentMode: currentMode,
          currentStrategy: currentStrategy,
          currentTierPreference: currentTierPreference,
          currentManualModel: currentManualModel,
          currentManualProviderId: currentManualProviderId,
          accounts: accounts,
          initialModels: initialModels,
          isLocalReady: isLocalReady,
          localInitError: localInitError,
          onRefreshModels: onRefreshModels,
          onTestSingleModel: onTestSingleModel,
          onRequestQuickAddKey: onRequestQuickAddKey,
        ),
      ),
    );
  }

  final isVi = Localizations.localeOf(context).languageCode == 'vi';
  final colors = Theme.of(context).colorScheme;
  final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
  final dialogRadius = visual.dialogRadius.clamp(10.0, 28.0);

  return showGeneralDialog<ModelSelectionResult>(
    context: context,
    barrierDismissible: true,
    barrierLabel: isVi ? 'Đóng' : 'Close',
    barrierColor: Colors.black54,
    transitionDuration: AlphaMotion.effective(
      context,
      const Duration(milliseconds: 240),
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AlphaMotion.easeOut,
        reverseCurve: AlphaMotion.easeIn,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (_, _, _) => SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Material(
            color: colors.surface,
            elevation: 16,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(dialogRadius),
              side: BorderSide(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
              child: _ModelSelectorContent(
                isBottomSheet: false,
                currentMode: currentMode,
                currentStrategy: currentStrategy,
                currentTierPreference: currentTierPreference,
                currentManualModel: currentManualModel,
                currentManualProviderId: currentManualProviderId,
                accounts: accounts,
                initialModels: initialModels,
                isLocalReady: isLocalReady,
                localInitError: localInitError,
                onRefreshModels: onRefreshModels,
                onTestSingleModel: onTestSingleModel,
                onRequestQuickAddKey: onRequestQuickAddKey,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ModelSelectorContent extends StatefulWidget {
  final bool isBottomSheet;
  final AiMode currentMode;
  final RotationStrategy currentStrategy;
  final KeyTierPreference currentTierPreference;
  final String? currentManualModel;
  final String? currentManualProviderId;
  final List<ApiKeyAccount> accounts;
  final List<AvailableAiModel> initialModels;
  final bool isLocalReady;
  final String? localInitError;
  final Future<List<AvailableAiModel>> Function({bool forceRefresh})
  onRefreshModels;
  final Future<ModelStatus> Function(
    ApiKeyAccount account,
    String modelName,
  )
  onTestSingleModel;
  final Future<List<ApiKeyAccount>?> Function(String? providerId)?
  onRequestQuickAddKey;

  const _ModelSelectorContent({
    required this.isBottomSheet,
    required this.currentMode,
    required this.currentStrategy,
    required this.currentTierPreference,
    required this.currentManualModel,
    required this.currentManualProviderId,
    required this.accounts,
    required this.initialModels,
    required this.isLocalReady,
    required this.localInitError,
    required this.onRefreshModels,
    required this.onTestSingleModel,
    this.onRequestQuickAddKey,
  });

  @override
  State<_ModelSelectorContent> createState() => _ModelSelectorContentState();
}

class _ModelSelectorContentState extends State<_ModelSelectorContent> {
  late AiMode _selectedMode;
  static const int _modelPageSize = 5;

  late RotationStrategy _selectedStrategy;
  late KeyTierPreference _selectedTierPreference;
  late List<ApiKeyAccount> _accounts;
  String? _selectedModel;
  String? _selectedProviderId;
  String? _missingProviderPromptId;
  late List<AvailableAiModel> _models;
  bool _loading = false;
  String _searchQuery = '';
  _ModelCapabilityFilter _filter = _ModelCapabilityFilter.all;
  String? _providerFilter;
  int _visibleModelCount = _modelPageSize;
  final Set<String> _testingModelKeys = {};
  final TextEditingController _searchController = TextEditingController();
  late final TextEditingController _manualModelController;

  @override
  void initState() {
    super.initState();
    _selectedMode = kIsWeb && widget.currentMode == AiMode.offline
        ? AiMode.auto
        : widget.currentMode;
    _selectedStrategy = widget.currentStrategy;
    _selectedTierPreference = widget.currentTierPreference;
    _accounts = List<ApiKeyAccount>.from(widget.accounts);
    _selectedModel = widget.currentManualModel;
    _selectedProviderId = widget.currentManualProviderId;
    if (_selectedProviderId != null) {
      _providerFilter = _selectedProviderId;
    }
    _manualModelController = TextEditingController(
      text: widget.currentManualModel ?? '',
    );
    _models = List<AvailableAiModel>.from(widget.initialModels);

    if (_models.isEmpty && _enabledAccounts.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh(false);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _manualModelController.dispose();
    super.dispose();
  }

  List<ApiKeyAccount> get _enabledAccounts => _accounts
      .where((a) => a.enabled && a.hasValidConfiguration)
      .toList(growable: false);

  Future<void> _triggerQuickAdd(String? providerId) async {
    final handler = widget.onRequestQuickAddKey;
    if (handler == null) return;
    final updated = await handler(providerId);
    if (!mounted || updated == null) return;
    setState(() {
      _accounts = updated;
      if (providerId != null &&
          ApiKeyPoolService.hasProviderConfigured(
            _enabledAccounts,
            providerId,
          )) {
        _missingProviderPromptId = null;
        _providerFilter = providerId;
        _visibleModelCount = _modelPageSize;
      }
    });
    await _refresh(false);
  }

  Future<void> _refresh(bool forceRefresh) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final updated = await widget.onRefreshModels(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _models = updated;
        _visibleModelCount = _modelPageSize;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).modelLoadFailed(error.toString()),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _testOneModel(AvailableAiModel model) async {
    final l10n = AppLocalizations.of(context);
    final matchingAccounts = _enabledAccounts
        .where((a) => a.providerId == model.providerId)
        .toList();
    if (matchingAccounts.isEmpty) return;

    final key = model.uniqueKey;
    setState(() => _testingModelKeys.add(key));
    try {
      final status = await widget.onTestSingleModel(
        matchingAccounts.first,
        model.name,
      );
      if (!mounted) return;
      setState(() {
        _models = _models
            .map(
              (m) => m.uniqueKey == key
                  ? m.copyWith(
                      status: status,
                      verificationSource: ModelVerificationSource.manualTest,
                    )
                  : m,
            )
            .toList(growable: false);
      });
      final message = switch (status) {
        ModelStatus.available => l10n.modelTestSuccess(model.name),
        ModelStatus.unavailable => l10n.modelTestUnavailable(model.name),
        ModelStatus.notTested => l10n.modelTestUncertain(model.name),
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _testingModelKeys.remove(key));
    }
  }

  List<AvailableAiModel> get _filteredChatModels {
    final query = _searchQuery.trim().toLowerCase();
    return _models
        .where((m) {
          if (!m.isUsableChatModel) return false;
          if (_providerFilter != null && m.providerId != _providerFilter) {
            return false;
          }
          switch (_filter) {
            case _ModelCapabilityFilter.all:
              break;
            case _ModelCapabilityFilter.free:
              if (!m.isFree) return false;
            case _ModelCapabilityFilter.vision:
              if (!m.supportsVision) return false;
            case _ModelCapabilityFilter.reasoning:
              if (!m.supportsReasoning) return false;
          }
          if (query.isNotEmpty) {
            final hay =
                '${m.name} ${m.displayName} ${m.providerName}'.toLowerCase();
            if (!hay.contains(query)) return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  void _selectMode(AiMode next, AppLocalizations l10n, bool isVi) {
    if (next == AiMode.auto &&
        !ApiKeyPoolService.hasAutoEligibleApiKey(_enabledAccounts)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Cần ít nhất 1 API Key.'
                : 'Requires at least 1 API Key.',
          ),
          action: widget.onRequestQuickAddKey != null
              ? SnackBarAction(
                  label: l10n.addApiKey,
                  onPressed: () => _triggerQuickAdd(null),
                )
              : null,
        ),
      );
      return;
    }
    if (next == AiMode.manual && _enabledAccounts.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.geminiApiKeyRequiredShort)));
      return;
    }
    setState(() => _selectedMode = next);
  }

  Widget _activeModeHeaderIcon(Color color) {
    return switch (_selectedMode) {
      AiMode.auto => AlphaSignatureIcon.autoAi(
        key: const ValueKey('hdr-auto'),
        size: 20,
        color: color,
      ),
      AiMode.manual => AlphaSignatureIcon.aiControls(
        key: const ValueKey('hdr-manual'),
        size: 20,
        color: color,
      ),
      AiMode.offline => AlphaSignatureIcon.localAi(
        key: const ValueKey('hdr-local'),
        size: 20,
        color: color,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final cardRadius = visual.cardRadius.clamp(6.0, 16.0);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final chatModels = _filteredChatModels;
    final providerIds = _models
        .where((m) => m.isUsableChatModel)
        .map((m) => m.providerId)
        .toSet()
        .toList();
    final visibleChatModels = chatModels
        .take(_visibleModelCount)
        .toList(growable: false);
    final remainingModelCount = chatModels.length - visibleChatModels.length;
    final nextExpandCount = remainingModelCount >= _modelPageSize
        ? _modelPageSize
        : remainingModelCount;

    final providerOptions = <String>[
      for (final preset in ProviderRegistry.presets)
        if (preset.id != ProviderRegistry.customId) preset.id,
      for (final id in providerIds)
        if (id != ProviderRegistry.customId &&
            !ProviderRegistry.presets.any((p) => p.id == id))
          id,
      if (providerIds.contains(ProviderRegistry.customId))
        ProviderRegistry.customId,
    ];
    final effectiveProviderFilter =
        (_providerFilter != null && providerOptions.contains(_providerFilter))
        ? _providerFilter
        : null;
    final otherCategories = ModelCategory.values
        .where(
          (c) =>
              c != ModelCategory.textOut &&
              _models.any((m) => m.category == c),
        )
        .toList();

    final canApply = switch (_selectedMode) {
      AiMode.auto => true,
      AiMode.manual =>
        _selectedModel != null && _selectedModel!.trim().isNotEmpty,
      AiMode.offline => !kIsWeb && widget.isLocalReady,
    };

    final activeManualProviderId =
        _selectedProviderId ??
        effectiveProviderFilter ??
        (_enabledAccounts.isNotEmpty
            ? _enabledAccounts.first.providerId
            : null);
    final activeManualPreset = ProviderRegistry.byId(
      activeManualProviderId ?? ProviderRegistry.googleId,
    );

    final modes = <AiMode>[
      AiMode.auto,
      AiMode.manual,
      if (!kIsWeb) AiMode.offline,
    ];

    final modeSubtitle = switch (_selectedMode) {
      AiMode.auto =>
        isVi ? 'Tự chọn key & model tối ưu.' : 'Auto-picks best key & model.',
      AiMode.manual =>
        isVi ? 'Tự chọn provider & model.' : 'Pick provider & model.',
      AiMode.offline =>
        isVi ? 'Chạy ngoại tuyến trên máy.' : 'Runs offline on device.',
    };

    final listBody = ListView(
      shrinkWrap: !widget.isBottomSheet,
      padding: EdgeInsets.zero,
      children: [
        if (!kIsWeb && _selectedMode == AiMode.offline) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(cardRadius),
              border: Border.all(
                color: widget.isLocalReady
                    ? colors.primary.withValues(alpha: 0.4)
                    : colors.outlineVariant,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(
                      visual.iconBtnRadius.clamp(4.0, 12.0),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: widget.isLocalReady
                      ? AlphaIcon(
                          AlphaIcons.checkCircle,
                          size: 18,
                          color: colors.primary,
                        )
                      : AlphaSignatureIcon.localAi(
                          size: 18,
                          color: colors.primary,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        LocalAiConstants.modelName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.isLocalReady
                            ? l10n.localModelReady(LocalAiConstants.modelName)
                            : widget.localInitError != null
                            ? '${l10n.localModelNotInitialized}: ${widget.localInitError}'
                            : l10n.localModelPreparing,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          Text(
            isVi ? 'Xoay vòng' : 'Rotation',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StrategyChip(
                label: l10n.strategySmartFallback,
                selected: _selectedStrategy == RotationStrategy.smartFallback,
                onTap: () => setState(
                  () => _selectedStrategy = RotationStrategy.smartFallback,
                ),
              ),
              _StrategyChip(
                label: l10n.strategyRoundRobin,
                selected: _selectedStrategy == RotationStrategy.roundRobin,
                onTap: () => setState(
                  () => _selectedStrategy = RotationStrategy.roundRobin,
                ),
              ),
              _StrategyChip(
                label: l10n.strategyPriorityOrder,
                selected: _selectedStrategy == RotationStrategy.priorityOrder,
                onTap: () => setState(
                  () => _selectedStrategy = RotationStrategy.priorityOrder,
                ),
              ),
            ],
          ),
        ],
        if (_selectedMode == AiMode.manual) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                isVi ? 'Loại API key' : 'Key Tier',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurfaceVariant,
                ),
              ),
              SegmentedButton<KeyTierPreference>(
                key: const ValueKey('model-selector-key-tier'),
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
                segments: [
                  ButtonSegment(
                    value: KeyTierPreference.autoBySensitivity,
                    label: Text(isVi ? 'Tự động' : 'Auto'),
                  ),
                  ButtonSegment(
                    value: KeyTierPreference.preferGeneralFree,
                    label: Text(isVi ? 'Miễn phí' : 'Free'),
                  ),
                  ButtonSegment(
                    value: KeyTierPreference.preferPaid,
                    label: Text(isVi ? 'Chỉ Paid' : 'Paid Only'),
                  ),
                ],
                selected: {_selectedTierPreference},
                onSelectionChanged: (selection) => setState(
                  () => _selectedTierPreference = selection.first,
                ),
              ),
            ],
          ),
          if (_selectedTierPreference !=
              KeyTierPreference.autoBySensitivity) ...[
            const SizedBox(height: 4),
            Text(
              switch (_selectedTierPreference) {
                KeyTierPreference.preferGeneralFree =>
                  isVi ? 'Chỉ dùng API Key.' : 'Uses API Key only.',
                KeyTierPreference.preferPaid =>
                  isVi ? 'Chỉ dùng API Key Paid.' : 'Uses API Key Paid only.',
                KeyTierPreference.autoBySensitivity => '',
              },
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            isVi ? 'Mã model' : 'Model ID',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _manualModelController,
            onChanged: (value) {
              final parsed = ProviderRegistry.parseManualModelInput(
                value,
                preferredProviderId: activeManualProviderId,
              );
              setState(() {
                _selectedModel =
                    parsed.modelId.isEmpty ? null : parsed.modelId;
                if (parsed.providerId != null &&
                    parsed.providerId!.isNotEmpty) {
                  _selectedProviderId = parsed.providerId;
                }
              });
            },
            decoration: InputDecoration(
              isDense: true,
              labelText: activeManualPreset.displayName,
              hintText: activeManualPreset.modelSyntaxExample,
              prefixIcon: const AlphaIcon(AlphaIcons.edit, size: 18),
              suffixIcon: _manualModelController.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const AlphaIcon(AlphaIcons.close, size: 18),
                      onPressed: () {
                        _manualModelController.clear();
                        setState(() => _selectedModel = null);
                      },
                    ),
            ),
          ),
          if (activeManualPreset.fallbackModels.isNotEmpty) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final sample in activeManualPreset.fallbackModels)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          sample,
                          style: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          _manualModelController.text = sample;
                          setState(() {
                            _selectedModel = sample;
                            _selectedProviderId = activeManualPreset.id;
                            _providerFilter = activeManualPreset.id;
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.responseModel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              if (chatModels.isNotEmpty)
                Text(
                  '${visibleChatModels.length}/${chatModels.length}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            key: ValueKey(
              'model-provider-dd-${effectiveProviderFilter ?? "all"}-${_enabledAccounts.length}',
            ),
            initialValue: effectiveProviderFilter,
            isExpanded: true,
            decoration: InputDecoration(
              isDense: true,
              labelText: isVi ? 'Nhà cung cấp' : 'Provider',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(
                  l10n.allProviders,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              for (final id in providerOptions)
                DropdownMenuItem<String?>(
                  value: id,
                  child: Builder(
                    builder: (_) {
                      final hasKey = ApiKeyPoolService.hasProviderConfigured(
                        _enabledAccounts,
                        id,
                      );
                      final preset = ProviderRegistry.byId(id);
                      return Row(
                        children: [
                          AlphaIcon(
                            hasKey ? AlphaIcons.checkCircle : AlphaIcons.lock,
                            size: 15,
                            color: hasKey
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              preset.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
            onChanged: (val) {
              setState(() {
                _visibleModelCount = _modelPageSize;
                _providerFilter = val;
                if (val == null) {
                  _missingProviderPromptId = null;
                  return;
                }
                final hasKey = ApiKeyPoolService.hasProviderConfigured(
                  _enabledAccounts,
                  val,
                );
                if (hasKey) {
                  _missingProviderPromptId = null;
                  if (_selectedProviderId != val) {
                    _manualModelController.clear();
                    _selectedModel = null;
                  }
                  _selectedProviderId = val;
                } else {
                  _missingProviderPromptId =
                      widget.onRequestQuickAddKey != null ? val : null;
                }
              });
            },
          ),
          if (_missingProviderPromptId != null &&
              widget.onRequestQuickAddKey != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.errorContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(cardRadius),
                border: Border.all(
                  color: colors.error.withValues(alpha: 0.5),
                ),
              ),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AlphaIcon(
                    AlphaIcons.keyOff,
                    color: colors.error,
                    size: 18,
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Text(
                      isVi
                          ? 'Cần API Key cho ${ProviderRegistry.byId(_missingProviderPromptId!).displayName}.'
                          : 'API Key required for ${ProviderRegistry.byId(_missingProviderPromptId!).displayName}.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () =>
                        _triggerQuickAdd(_missingProviderPromptId),
                    child: Text(l10n.addApiKey),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() {
              _searchQuery = value;
              _visibleModelCount = _modelPageSize;
            }),
            decoration: InputDecoration(
              hintText: l10n.searchModelsHint,
              prefixIcon: const AlphaIcon(AlphaIcons.search, size: 19),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      icon: const AlphaIcon(AlphaIcons.close, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _visibleModelCount = _modelPageSize;
                        });
                      },
                    ),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in _ModelCapabilityFilter.values) ...[
                  FilterChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(switch (item) {
                      _ModelCapabilityFilter.all => l10n.filterAll,
                      _ModelCapabilityFilter.free => l10n.filterFree,
                      _ModelCapabilityFilter.vision => l10n.filterVision,
                      _ModelCapabilityFilter.reasoning => l10n.filterReasoning,
                    }),
                    selected: _filter == item,
                    onSelected: (_) => setState(() {
                      _filter = item;
                      _visibleModelCount = _modelPageSize;
                    }),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_enabledAccounts.isEmpty)
            Text(
              l10n.addApiKeyToLoadModels,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            )
          else if (chatModels.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                l10n.noModelsMatchingFilter,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            )
          else ...[
            ...visibleChatModels.map((model) {
              final isSelected =
                  model.name == _selectedModel &&
                  (_selectedProviderId == null ||
                      _selectedProviderId == model.providerId);
              final isTesting = _testingModelKeys.contains(model.uniqueKey);
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _ModelTile(
                  model: model,
                  isSelected: isSelected,
                  isTesting: isTesting,
                  activeFilter: _filter,
                  freeLabel: model.isFree ? l10n.freeBadge : 'Paid',
                  visionLabel: l10n.visionBadge,
                  reasoningLabel: l10n.reasoningBadge,
                  testTooltip: l10n.testSingleModel,
                  onTap: () {
                    _manualModelController.text = model.name;
                    setState(() {
                      _selectedModel = model.name;
                      _selectedProviderId = model.providerId;
                    });
                  },
                  onTest: () => _testOneModel(model),
                ),
              );
            }),
            if (remainingModelCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: OutlinedButton.icon(
                  key: const ValueKey('model-selector-more-btn'),
                  onPressed: () => setState(
                    () => _visibleModelCount += _modelPageSize,
                  ),
                  icon: const AlphaIcon(AlphaIcons.chevronDown, size: 16),
                  label: Text(
                    isVi
                        ? 'Xem thêm (+$nextExpandCount)'
                        : 'More (+$nextExpandCount)',
                  ),
                ),
              ),
          ],
        ],
        if (otherCategories.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(cardRadius),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.65),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(horizontal: 14),
              childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
              title: Text(
                l10n.otherModelGroups,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              children: [
                for (final category in otherCategories)
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    title: Text(_categoryName(l10n, category)),
                    subtitle: Text(
                      l10n.modelsCount(
                        _models.where((m) => m.category == category).length,
                      ),
                    ),
                    trailing: const AlphaIcon(AlphaIcons.chevronRight, size: 18),
                    onTap: () => _showCategoryDialog(l10n, category),
                  ),
              ],
            ),
          ),
        ],
        if (_selectedMode == AiMode.manual && chatModels.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            isVi ? 'Lọc theo metadata provider.' : 'Filtered via metadata.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );

    final animatedContent = AnimatedSwitcher(
      duration: AlphaMotion.effective(context, const Duration(milliseconds: 200)),
      switchInCurve: AlphaMotion.easeOut,
      switchOutCurve: AlphaMotion.easeIn,
      child: KeyedSubtree(
        key: ValueKey('model-tab-${_selectedMode.name}'),
        child: listBody,
      ),
    );

    final viewInsetBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        widget.isBottomSheet ? 4 : 20,
        20,
        16 + (widget.isBottomSheet ? viewInsetBottom : 0),
      ),
      child: Column(
        mainAxisSize: widget.isBottomSheet
            ? MainAxisSize.max
            : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(
                    visual.iconBtnRadius.clamp(6.0, 14.0),
                  ),
                ),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: disableAnim
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: _activeModeHeaderIcon(colors.primary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.selectAiModel,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      l10n.activeKeysSummary(
                        _enabledAccounts.length,
                        _accounts.length,
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedRefreshButton(
                tooltip: l10n.reloadModels,
                spinning: _loading,
                onPressed: _loading ? null : () => _refresh(true),
              ),
            ],
          ),
          if (_loading) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: const LinearProgressIndicator(minHeight: 2),
            ),
          ],
          const SizedBox(height: 14),
          _ModeSwitcherBar(
            modes: modes,
            selected: _selectedMode,
            labelFor: (m) => switch (m) {
              AiMode.auto => l10n.auto,
              AiMode.manual => l10n.manual,
              AiMode.offline => l10n.localAi,
            },
            onSelected: (m) => _selectMode(m, l10n, isVi),
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 160),
            child: Align(
              key: ValueKey('sub-${_selectedMode.name}'),
              alignment: Alignment.centerLeft,
              child: Text(
                modeSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (widget.isBottomSheet)
            Expanded(child: animatedContent)
          else
            Flexible(
              child: AnimatedSize(
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: animatedContent,
              ),
            ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.cancel),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: canApply
                    ? () {
                        String? finalModel = _selectedModel;
                        String? finalProvider = _selectedProviderId;
                        if (_selectedMode == AiMode.manual) {
                          final parsed = ProviderRegistry.parseManualModelInput(
                            _manualModelController.text.isNotEmpty
                                ? _manualModelController.text
                                : (_selectedModel ?? ''),
                            preferredProviderId: activeManualProviderId,
                          );
                          finalModel = parsed.modelId;
                          finalProvider = parsed.providerId;
                        }
                        Navigator.of(context).pop(
                          ModelSelectionResult(
                            mode: _selectedMode,
                            strategy: _selectedStrategy,
                            tierPreference: _selectedMode == AiMode.manual
                                ? _selectedTierPreference
                                : KeyTierPreference.autoBySensitivity,
                            manualModel: finalModel,
                            manualProviderId: finalProvider,
                          ),
                        );
                      }
                    : null,
                child: Text(l10n.apply),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _categoryName(AppLocalizations l10n, ModelCategory category) =>
      switch (category) {
        ModelCategory.textOut => l10n.modelCategoryTextOut,
        ModelCategory.image => l10n.modelCategoryImage,
        ModelCategory.video => l10n.modelCategoryVideo,
        ModelCategory.audio => l10n.modelCategoryAudio,
        ModelCategory.embedding => l10n.modelCategoryEmbedding,
        ModelCategory.other => l10n.modelCategoryOther,
      };

  Future<void> _showCategoryDialog(
    AppLocalizations l10n,
    ModelCategory category,
  ) async {
    final items = _models.where((m) => m.category == category).toList();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final dialogRadius = visual.dialogRadius.clamp(10.0, 28.0);

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.close,
      barrierColor: Colors.black54,
      transitionDuration: AlphaMotion.effective(
        context,
        const Duration(milliseconds: 220),
      ),
      transitionBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AlphaMotion.easeOut,
          reverseCurve: AlphaMotion.easeIn,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
      pageBuilder: (menuContext, _, _) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Material(
              color: colors.surface,
              elevation: 16,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(dialogRadius),
                side: BorderSide(color: colors.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 420,
                  maxHeight: 480,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _categoryName(l10n, category),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.close,
                            onPressed: () => Navigator.pop(menuContext),
                            icon: const AlphaIcon(AlphaIcons.close, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            l10n.modelNoCategory,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, index) {
                              final model = items[index];
                              return ListTile(
                                dense: true,
                                leading: AlphaIcon(
                                  AlphaIcons.memory,
                                  color: colors.primary,
                                  size: 18,
                                ),
                                title: Text(model.displayName),
                                subtitle: Text(
                                  '${model.providerName} • ${model.name}',
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sliding-pill mode switcher matching the active theme's single accent color.
class _ModeSwitcherBar extends StatelessWidget {
  final List<AiMode> modes;
  final AiMode selected;
  final String Function(AiMode) labelFor;
  final ValueChanged<AiMode> onSelected;

  const _ModeSwitcherBar({
    required this.modes,
    required this.selected,
    required this.labelFor,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final outerRadius = visual.buttonRadius.clamp(8.0, 999.0);
    final innerRadius = (outerRadius - 3).clamp(5.0, 999.0);
    final selectedIndex = modes.indexOf(selected).clamp(0, modes.length - 1);

    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(outerRadius),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / modes.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: duration,
                curve: Curves.easeOutCubic,
                left: slotWidth * selectedIndex,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(innerRadius),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.42),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final mode in modes)
                    Expanded(
                      child: _ModeTabButton(
                        mode: mode,
                        label: labelFor(mode),
                        isSelected: mode == selected,
                        borderRadius: innerRadius,
                        onTap: () => onSelected(mode),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final AiMode mode;
  final String label;
  final bool isSelected;
  final double borderRadius;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.mode,
    required this.label,
    required this.isSelected,
    required this.borderRadius,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fg = isSelected ? colors.primary : colors.onSurfaceVariant;

    final icon = switch (mode) {
      AiMode.auto => AlphaSignatureIcon.autoAi(size: 16, color: fg),
      AiMode.manual => AlphaSignatureIcon.aiControls(size: 16, color: fg),
      AiMode.offline => AlphaSignatureIcon.localAi(size: 16, color: fg),
    };

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(borderRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StrategyChip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StrategyChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_StrategyChip> createState() => _StrategyChipState();
}

class _StrategyChipState extends State<_StrategyChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final radius = visual.buttonRadius.clamp(6.0, 999.0);
    final active = widget.selected;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: active
              ? colors.primary.withValues(alpha: 0.14)
              : (_hovered
                    ? colors.primary.withValues(alpha: 0.06)
                    : colors.surfaceContainerLow),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: active
                ? colors.primary.withValues(alpha: 0.55)
                : (_hovered
                      ? colors.primary.withValues(alpha: 0.35)
                      : colors.outlineVariant.withValues(alpha: 0.7)),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSize(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    child: active
                        ? Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: AlphaIcon(
                              AlphaIcons.check,
                              size: 14,
                              color: colors.primary,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  Text(
                    widget.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? colors.primary : colors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModelTile extends StatefulWidget {
  final AvailableAiModel model;
  final bool isSelected;
  final bool isTesting;
  final _ModelCapabilityFilter activeFilter;
  final String freeLabel;
  final String visionLabel;
  final String reasoningLabel;
  final String testTooltip;
  final VoidCallback onTap;
  final VoidCallback onTest;

  const _ModelTile({
    required this.model,
    required this.isSelected,
    required this.isTesting,
    required this.activeFilter,
    required this.freeLabel,
    required this.visionLabel,
    required this.reasoningLabel,
    required this.testTooltip,
    required this.onTap,
    required this.onTest,
  });

  @override
  State<_ModelTile> createState() => _ModelTileState();
}

class _ModelTileState extends State<_ModelTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final radius = visual.cardRadius.clamp(6.0, 16.0);
    final model = widget.model;
    final selected = widget.isSelected;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected
              ? colors.primary.withValues(alpha: 0.11)
              : (_hovered
                    ? colors.primary.withValues(alpha: 0.05)
                    : colors.surfaceContainerLow),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: selected
                ? colors.primary
                : (_hovered
                      ? colors.primary.withValues(alpha: 0.42)
                      : colors.outlineVariant.withValues(alpha: 0.65)),
            width: selected ? 1.3 : 1.0,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          model.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: selected ? colors.primary : colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${model.providerName} • ${model.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: [
                            _tagChip(
                              widget.freeLabel,
                              model.isFree
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                              accent:
                                  model.isFree ||
                                  widget.activeFilter ==
                                      _ModelCapabilityFilter.free,
                              colors: colors,
                            ),
                            if (model.supportsVision)
                              _tagChip(
                                widget.visionLabel,
                                widget.activeFilter ==
                                        _ModelCapabilityFilter.vision
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                accent:
                                    widget.activeFilter ==
                                    _ModelCapabilityFilter.vision,
                                colors: colors,
                              ),
                            if (model.supportsReasoning)
                              _tagChip(
                                widget.reasoningLabel,
                                widget.activeFilter ==
                                        _ModelCapabilityFilter.reasoning
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                accent:
                                    widget.activeFilter ==
                                    _ModelCapabilityFilter.reasoning,
                                colors: colors,
                              ),
                            if (!model.supportsVision &&
                                !model.supportsReasoning)
                              _tagChip(
                                'Chat',
                                colors.onSurfaceVariant,
                                accent: false,
                                colors: colors,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: widget.testTooltip,
                    onPressed: widget.isTesting ? null : widget.onTest,
                    icon: widget.isTesting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : AlphaIcon(
                            AlphaIcons.bolt,
                            size: 18,
                            color: _hovered
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                  ),
                  if (selected)
                    AlphaIcon(
                      AlphaIcons.checkCircle,
                      color: colors.primary,
                      size: 20,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tagChip(
    String label,
    Color color, {
    required bool accent,
    required ColorScheme colors,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: accent
            ? colors.primary.withValues(alpha: 0.13)
            : colors.surfaceContainerHighest.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
