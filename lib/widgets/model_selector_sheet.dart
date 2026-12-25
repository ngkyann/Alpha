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
  Future<List<ApiKeyAccount>?> Function(String? providerId)? onRequestQuickAddKey,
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

  return showDialog<ModelSelectionResult>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 740),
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
          ApiKeyPoolService.hasProviderConfigured(_enabledAccounts, providerId)) {
        _missingProviderPromptId = null;
        _providerFilter = providerId;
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
      setState(() => _models = updated);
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _testingModelKeys.remove(key));
    }
  }

  List<AvailableAiModel> get _filteredChatModels {
    final providerIds = _models
        .where((m) => m.isUsableChatModel)
        .map((m) => m.providerId)
        .toSet();
    final effectiveFilter =
        (_providerFilter != null && providerIds.contains(_providerFilter))
        ? _providerFilter
        : null;
    final query = _searchQuery.trim().toLowerCase();
    return _models.where((m) {
      if (!m.isUsableChatModel) return false;
      if (effectiveFilter != null && m.providerId != effectiveFilter) {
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
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColors = theme.extension<AppStatusColors>();
    final chatModels = _filteredChatModels;
    final providerIds = _models
        .where((m) => m.isUsableChatModel)
        .map((m) => m.providerId)
        .toSet()
        .toList();
    final effectiveProviderFilter =
        (_providerFilter != null && providerIds.contains(_providerFilter))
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
        (_enabledAccounts.isNotEmpty ? _enabledAccounts.first.providerId : null);
    final activeManualPreset = ProviderRegistry.byId(
      activeManualProviderId ?? ProviderRegistry.googleId,
    );
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    final viewInsetBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        widget.isBottomSheet ? 4 : 18,
        20,
        16 + (widget.isBottomSheet ? viewInsetBottom : 0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.selectAiModel,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.activeKeysSummary(
                        _enabledAccounts.length,
                        _accounts.length,
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.reloadModels,
                onPressed: _loading ? null : () => _refresh(true),
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const AlphaIcon(AlphaIcons.refresh),
              ),
            ],
          ),
          if (_loading) ...[
            const SizedBox(height: 6),
            const LinearProgressIndicator(minHeight: 2),
          ],
          const SizedBox(height: 12),
          SegmentedButton<AiMode>(
            segments: [
              ButtonSegment(
                value: AiMode.auto,
                icon: const AlphaSignatureIcon.autoAi(size: 17),
                label: Text(l10n.auto),
              ),
              ButtonSegment(
                value: AiMode.manual,
                icon: const AlphaSignatureIcon.aiControls(size: 17),
                label: Text(l10n.manual),
              ),
              if (!kIsWeb)
                ButtonSegment(
                  value: AiMode.offline,
                  icon: const AlphaSignatureIcon.localAi(size: 17),
                  label: Text(l10n.localAi),
                ),
            ],
            selected: {_selectedMode},
            showSelectedIcon: false,
            onSelectionChanged: (selection) {
              final next = selection.first;
              if (next == AiMode.auto &&
                  !ApiKeyPoolService.hasAutoEligibleApiKey(_enabledAccounts)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isVi
                          ? 'Chế độ Tự động cần ít nhất 1 API Key.'
                          : 'Auto mode requires at least 1 API Key.',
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
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.geminiApiKeyRequiredShort)),
                );
                return;
              }
              setState(() => _selectedMode = next);
            },
          ),
          const SizedBox(height: 6),
          Text(
            switch (_selectedMode) {
              AiMode.auto => l10n.autoDescription,
              AiMode.manual => l10n.manualDescription,
              AiMode.offline => l10n.localAiDescription,
            },
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Expanded(
            child: AnimatedSwitcher(
              duration: AlphaMotion.effective(context, AlphaMotion.fast),
              switchInCurve: AlphaMotion.easeOut,
              child: KeyedSubtree(
                key: ValueKey('model-tab-${_selectedMode.name}'),
                child: ListView(
              children: [
                if (!kIsWeb && _selectedMode == AiMode.offline) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            !kIsWeb && widget.isLocalReady
                                ? AlphaIcon(
                                    AlphaIcons.checkCircle,
                                    size: 20,
                                    color: statusColors?.success ?? colors.primary,
                                  )
                                : AlphaSignatureIcon.localAi(
                                    size: 20,
                                    color: colors.primary,
                                  ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                LocalAiConstants.modelName,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          kIsWeb
                              ? (isVi
                                    ? 'AI Local tích hợp chạy trực tiếp trên Android, iOS, Windows, Linux và macOS. Trên trình duyệt Web, bạn có thể chọn Thủ công với nhà cung cấp Ollama để chạy model nội bộ.'
                                    : 'On-device Local AI runs natively on Android, iOS, Windows, Linux, and macOS. In a web browser, choose Manual with Ollama for local models.')
                              : widget.isLocalReady
                              ? l10n.localModelReady(LocalAiConstants.modelName)
                              : widget.localInitError != null
                              ? '${l10n.localModelNotInitialized}: ${widget.localInitError}'
                              : l10n.localModelPreparing,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Text(
                    l10n.rotationStrategy,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.strategySmartFallback),
                        selected:
                            _selectedStrategy == RotationStrategy.smartFallback,
                        onSelected: (_) => setState(
                          () =>
                              _selectedStrategy = RotationStrategy.smartFallback,
                        ),
                      ),
                      ChoiceChip(
                        label: Text(l10n.strategyRoundRobin),
                        selected:
                            _selectedStrategy == RotationStrategy.roundRobin,
                        onSelected: (_) => setState(
                          () => _selectedStrategy = RotationStrategy.roundRobin,
                        ),
                      ),
                      ChoiceChip(
                        label: Text(l10n.strategyPriorityOrder),
                        selected:
                            _selectedStrategy == RotationStrategy.priorityOrder,
                        onSelected: (_) => setState(
                          () =>
                              _selectedStrategy = RotationStrategy.priorityOrder,
                        ),
                      ),
                    ],
                  ),
                ],
                if (_selectedMode == AiMode.manual) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        isVi ? 'Loại API key' : 'Key Tier',
                        style: theme.textTheme.labelLarge,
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
                            label: const Text('Free'),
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
                    const SizedBox(height: 3),
                    Text(
                      switch (_selectedTierPreference) {
                        KeyTierPreference.preferGeneralFree =>
                          isVi
                              ? 'Chỉ dùng key ở Ngăn 1 (Free/chung).'
                              : 'Uses Slot 1 keys only (Free / general pool).',
                        KeyTierPreference.preferPaid =>
                          isVi
                              ? 'Chỉ dùng key trả phí ở Ngăn 2.'
                              : 'Uses Slot 2 paid keys only.',
                        KeyTierPreference.autoBySensitivity => '',
                      },
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    isVi ? 'Mã model thủ công' : 'Model ID',
                    style: theme.textTheme.labelLarge,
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
                      hintText: isVi
                          ? 'VD: ${activeManualPreset.modelSyntaxExample}'
                          : 'e.g. ${activeManualPreset.modelSyntaxExample}',
                      prefixIcon: const AlphaIcon(AlphaIcons.edit, size: 19),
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
                  Text(l10n.responseModel, style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText: l10n.searchModelsHint,
                      prefixIcon: const AlphaIcon(AlphaIcons.search, size: 20),
                      suffixIcon: _searchQuery.isEmpty
                          ? null
                          : IconButton(
                              icon: const AlphaIcon(AlphaIcons.close, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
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
                            label: Text(switch (item) {
                              _ModelCapabilityFilter.all => l10n.filterAll,
                              _ModelCapabilityFilter.free => l10n.filterFree,
                              _ModelCapabilityFilter.vision => l10n.filterVision,
                              _ModelCapabilityFilter.reasoning =>
                                l10n.filterReasoning,
                            }),
                            selected: _filter == item,
                            onSelected: (_) => setState(() => _filter = item),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (providerIds.length > 1) ...[
                          const SizedBox(width: 4),
                          DropdownButton<String?>(
                            value: effectiveProviderFilter,
                            underline: const SizedBox.shrink(),
                            hint: Text(l10n.allProviders),
                            items: [
                              DropdownMenuItem<String?>(
                                value: null,
                                child: Text(l10n.allProviders),
                              ),
                              ...providerIds.map(
                                (id) => DropdownMenuItem<String?>(
                                  value: id,
                                  child: Text(
                                    ProviderRegistry.byId(id).displayName,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (val) =>
                                setState(() => _providerFilter = val),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (widget.onRequestQuickAddKey != null) ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final preset in ProviderRegistry.presets.where(
                            (p) => p.id != ProviderRegistry.customId,
                          )) ...[
                            Builder(
                              builder: (context) {
                                final hasKey =
                                    ApiKeyPoolService.hasProviderConfigured(
                                      _enabledAccounts,
                                      preset.id,
                                    );
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ActionChip(
                                    avatar: AlphaIcon(
                                      hasKey
                                          ? AlphaIcons.checkCircle
                                          : AlphaIcons.lock,
                                      size: 15,
                                      color: hasKey
                                          ? (statusColors?.success ??
                                                colors.primary)
                                          : colors.onSurfaceVariant,
                                    ),
                                    label: Text(preset.displayName),
                                    onPressed: () {
                                      if (hasKey) {
                                        setState(() {
                                          _missingProviderPromptId = null;
                                          final togglingOff =
                                              _providerFilter == preset.id;
                                          _providerFilter = togglingOff
                                              ? null
                                              : preset.id;
                                          if (!togglingOff) {
                                            if (_selectedProviderId !=
                                                preset.id) {
                                              _manualModelController.clear();
                                              _selectedModel = null;
                                            }
                                            _selectedProviderId = preset.id;
                                          }
                                        });
                                      } else {
                                        setState(
                                          () => _missingProviderPromptId =
                                              preset.id,
                                        );
                                      }
                                    },
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_missingProviderPromptId != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.errorContainer.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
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
                              size: 20,
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 360),
                              child: Text(
                                Localizations.localeOf(context).languageCode ==
                                        'vi'
                                    ? 'Để dùng ${ProviderRegistry.byId(_missingProviderPromptId!).displayName}, bạn bắt buộc nhập API Key cho nhà cung cấp này.'
                                    : 'Using ${ProviderRegistry.byId(_missingProviderPromptId!).displayName} requires adding an API Key for this provider.',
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
                  ],
                  if (_enabledAccounts.isEmpty)
                    Text(
                      l10n.addApiKeyToLoadModels,
                      style: theme.textTheme.bodySmall,
                    )
                  else if (chatModels.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        l10n.noModelsMatchingFilter,
                        style: theme.textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    ...chatModels.map((model) {
                      final isSelected =
                          model.name == _selectedModel &&
                          (_selectedProviderId == null ||
                              _selectedProviderId == model.providerId);
                      final isTesting = _testingModelKeys.contains(
                        model.uniqueKey,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: isSelected
                              ? colors.primaryContainer.withValues(alpha: 0.42)
                              : colors.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isSelected
                                  ? colors.primary
                                  : colors.outlineVariant,
                              width: isSelected ? 1.4 : 0.8,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              _manualModelController.text = model.name;
                              setState(() {
                                _selectedModel = model.name;
                                _selectedProviderId = model.providerId;
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          model.displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${model.providerName} • ${model.name}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 4,
                                          runSpacing: 4,
                                          children: [
                                            _tagChip(
                                              model.isFree
                                                  ? l10n.freeBadge
                                                  : 'Paid',
                                              model.isFree
                                                  ? (statusColors?.success ??
                                                        colors.primary)
                                                  : colors.tertiary,
                                            ),
                                            _tagChip(
                                              model.supportsReasoning
                                                  ? l10n.reasoningBadge
                                                  : model.supportsVision
                                                  ? l10n.visionBadge
                                                  : 'Chat',
                                              model.supportsReasoning
                                                  ? colors.secondary
                                                  : model.supportsVision
                                                  ? (statusColors?.info ??
                                                        colors.primary)
                                                  : colors.onSurfaceVariant,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: l10n.testSingleModel,
                                    onPressed: isTesting
                                        ? null
                                        : () => _testOneModel(model),
                                    icon: isTesting
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const AlphaIcon(
                                            AlphaIcons.bolt,
                                            size: 18,
                                          ),
                                  ),
                                  if (isSelected)
                                    AlphaIcon(
                                      AlphaIcons.checkCircle,
                                      color: colors.primary,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                ],
                if (otherCategories.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      l10n.otherModelGroups,
                      style: theme.textTheme.labelLarge,
                    ),
                    children: [
                      for (final category in otherCategories)
                        ListTile(
                          dense: true,
                          title: Text(_categoryName(l10n, category)),
                          subtitle: Text(
                            l10n.modelsCount(
                              _models
                                  .where((m) => m.category == category)
                                  .length,
                            ),
                          ),
                          trailing: const AlphaIcon(AlphaIcons.chevronRight),
                          onTap: () => _showCategoryDialog(l10n, category),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  l10n.zeroTokenDiscoveryHint,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
              ),
            ),
          ),
          const SizedBox(height: 10),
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

  Widget _tagChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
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
    await showDialog<void>(
      context: context,
      builder: (menuContext) => AlertDialog(
        title: Text(_categoryName(l10n, category)),
        content: SizedBox(
          width: 420,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: items.isEmpty
                ? Text(l10n.modelNoCategory)
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final model = items[index];
                      return ListTile(
                        dense: true,
                        leading: const AlphaIcon(AlphaIcons.memory),
                        title: Text(model.displayName),
                        subtitle: Text(
                          '${model.providerName} • ${model.name}',
                        ),
                      );
                    },
                  ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(menuContext),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }
}
