import 'package:flutter/material.dart';

import '../core/theme_manager.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import '../models/model_stats.dart';
import '../services/api_key_pool_service.dart';
import '../services/model_discovery_service.dart';
import '../services/model_ping_coordinator.dart';
import '../services/model_stats_service.dart';
import '../widgets/alpha_icons.dart';
import '../widgets/animated_nav_icons.dart';

/// Single-column Model Analytics leaderboard anchored to Artificial Analysis
/// (`https://artificialanalysis.ai/`) initial baseline scores and updated by
/// real user telemetry + lightweight `"Kiểm tra phản hồi"` ping checks.
class ModelStatsScreen extends StatefulWidget {
  const ModelStatsScreen({super.key});

  @override
  State<ModelStatsScreen> createState() => _ModelStatsScreenState();
}

class _ModelStatsScreenState extends State<ModelStatsScreen> {
  static const int _maxBatchPingCount = 6;

  final _poolService = ApiKeyPoolService();
  final _discovery = ModelDiscoveryService();
  final _statsService = ModelStatsService();
  final _pingCoordinator = ModelPingCoordinator.instance;

  bool _loading = true;
  bool _switching = false;
  int _loadSeq = 0;

  PromptIntent _selectedIntent = PromptIntent.quickChat;
  String? _providerFilter;
  List<ApiKeyAccount> _enabledAccounts = const [];
  List<AvailableAiModel> _cachedModels = const [];
  List<ModelPpEvaluation> _evaluations = const [];

  @override
  void initState() {
    super.initState();
    _pingCoordinator.revision.addListener(_onPingStateChanged);
    _pingCoordinator.statsRevision.addListener(_onPingStatsPersisted);
    _load();
  }

  @override
  void dispose() {
    _pingCoordinator.revision.removeListener(_onPingStateChanged);
    _pingCoordinator.statsRevision.removeListener(_onPingStatsPersisted);
    super.dispose();
  }

  void _onPingStateChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onPingStatsPersisted() {
    if (!mounted || _cachedModels.isEmpty) return;
    _refreshRankingsOnly();
  }

  Future<void> _refreshRankingsOnly() async {
    try {
      final ranked = await _statsService.rankModelsForPrompt(
        models: _cachedModels,
        intent: _selectedIntent,
      );
      if (!mounted) return;
      setState(() => _evaluations = ranked);
    } catch (_) {}
  }

  Future<void> _load({bool showSpinner = true}) async {
    final reqId = ++_loadSeq;
    if (showSpinner) {
      setState(() => _loading = true);
    } else {
      setState(() => _switching = true);
    }
    try {
      final accounts = await _poolService.loadAccounts();
      final enabled = accounts
          .where((a) => a.enabled && a.hasValidConfiguration)
          .toList(growable: false);
      final models = enabled.isEmpty
          ? <AvailableAiModel>[]
          : await _discovery.getModelsForPool(enabled);
      final ranked = await _statsService.rankModelsForPrompt(
        models: models,
        intent: _selectedIntent,
      );
      if (!mounted || reqId != _loadSeq) return;
      setState(() {
        _enabledAccounts = enabled;
        _cachedModels = models;
        _evaluations = ranked;
        _loading = false;
        _switching = false;
      });
    } catch (_) {
      if (mounted && reqId == _loadSeq) {
        setState(() {
          _loading = false;
          _switching = false;
        });
      }
    }
  }

  Future<void> _switchIntent(PromptIntent intent) async {
    final reqId = ++_loadSeq;
    setState(() {
      _selectedIntent = intent;
      _switching = true;
    });
    if (_cachedModels.isEmpty) {
      await _load(showSpinner: false);
      return;
    }
    try {
      final ranked = await _statsService.rankModelsForPrompt(
        models: _cachedModels,
        intent: intent,
      );
      if (!mounted || reqId != _loadSeq) return;
      setState(() {
        _evaluations = ranked;
        _switching = false;
      });
    } catch (_) {
      if (mounted && reqId == _loadSeq) {
        setState(() => _switching = false);
      }
    }
  }

  ApiKeyAccount? _accountForModel(AvailableAiModel model) {
    for (final acc in _enabledAccounts) {
      if (acc.providerId == model.providerId) return acc;
    }
    return null;
  }

  void _runResponseCheck(List<ModelPpEvaluation> targets) {
    if (targets.isEmpty) return;
    final subset = targets
        .where((e) => !_pingCoordinator.isPinging(e.model.uniqueKey))
        .take(_maxBatchPingCount)
        .map((e) => e.model)
        .toList(growable: false);
    if (subset.isEmpty) return;
    _pingCoordinator.pingManyParallel(
      models: subset,
      accounts: _enabledAccounts,
      intent: _selectedIntent,
    );
  }

  void _runSinglePing(AvailableAiModel model) {
    if (_pingCoordinator.isPinging(model.uniqueKey)) return;
    _pingCoordinator.pingOne(
      model: model,
      account: _accountForModel(model),
      intent: _selectedIntent,
    );
  }

  Future<void> _clearStats() async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isVi ? 'Xóa thống kê?' : 'Reset stats?'),
        content: Text(
          isVi
              ? 'Đặt lại lượt gọi và độ trễ về 0.'
              : 'Reset call counts and latency to 0.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isVi ? 'Hủy' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isVi ? 'Xóa' : 'Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _statsService.clearAllStats();
    _pingCoordinator.clearResults();
    if (!mounted) return;
    await _load(showSpinner: false);
  }

  String _tierLabel(ModelCostTier tier, bool isVi) => switch (tier) {
    ModelCostTier.free => 'Free',
    ModelCostTier.low => isVi ? 'Thấp' : 'Low',
    ModelCostTier.medium => isVi ? 'Vừa' : 'Mid',
    ModelCostTier.high => isVi ? 'Cao' : 'High',
  };

  String _intentLabel(PromptIntent intent, bool isVi) => switch (intent) {
    PromptIntent.quickChat => isVi ? 'Chat nhanh' : 'Quick Chat',
    PromptIntent.coding => isVi ? 'Lập trình' : 'Coding',
    PromptIntent.reasoning => isVi ? 'Suy luận' : 'Reasoning',
    PromptIntent.summarization => isVi ? 'Tóm tắt' : 'Summary',
    PromptIntent.creative => isVi ? 'Sáng tạo' : 'Creative',
    PromptIntent.vision => isVi ? 'Hình ảnh' : 'Vision',
    PromptIntent.longContext => isVi ? 'Ngữ cảnh dài' : 'Long Context',
  };

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColors = theme.extension<AppStatusColors>();

    final totalCalls = _evaluations.fold<int>(
      0,
      (sum, e) => sum + e.stats.totalCalls,
    );
    final totalSuccess = _evaluations.fold<int>(
      0,
      (sum, e) => sum + e.stats.successCalls,
    );
    final overallSuccessPct =
        totalCalls == 0 ? 0.0 : (totalSuccess / totalCalls) * 100.0;

    final latencySamples = _evaluations
        .where((e) => e.stats.avgFirstChunkMs > 0)
        .map((e) => e.stats.avgFirstChunkMs)
        .toList(growable: false);
    final avgLatencyMs = latencySamples.isEmpty
        ? 0.0
        : latencySamples.reduce((a, b) => a + b) / latencySamples.length;

    final providerIds =
        _evaluations.map((e) => e.model.providerId).toSet().toList();
    final effectiveProviderFilter =
        (_providerFilter != null && providerIds.contains(_providerFilter))
        ? _providerFilter
        : null;
    final filtered = effectiveProviderFilter == null
        ? _evaluations
        : _evaluations
              .where((e) => e.model.providerId == effectiveProviderFilter)
              .toList(growable: false);
    final activePingCount = _pingCoordinator.activeCount;
    final hasIdleBatchTarget = filtered
        .take(_maxBatchPingCount)
        .any((e) => !_pingCoordinator.isPinging(e.model.uniqueKey));

    return Scaffold(
      appBar: AppBar(
        title: Text(isVi ? 'Thống kê model' : 'Model Analytics'),
        actions: [
          AnimatedRefreshButton(
            tooltip: isVi ? 'Làm mới' : 'Refresh',
            spinning: _switching,
            onPressed: () => _load(showSpinner: false),
          ),
          IconButton(
            tooltip: isVi ? 'Xóa thống kê' : 'Reset',
            onPressed: (totalCalls == 0 && _pingCoordinator.lastResults.isEmpty)
                ? null
                : _clearStats,
            icon: const AlphaIcon(AlphaIcons.deleteSweep),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Vertical single-column category selector dropdown
                    DropdownButtonFormField<PromptIntent>(
                      key: const ValueKey('model-stats-category-dropdown'),
                      initialValue: _selectedIntent,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: isVi ? 'Phân loại' : 'Category',
                        prefixIcon: const AlphaIcon(
                          AlphaIcons.category,
                          size: 18,
                        ),
                      ),
                      items: PromptIntent.values
                          .map(
                            (intent) => DropdownMenuItem<PromptIntent>(
                              value: intent,
                              child: Text(_intentLabel(intent, isVi)),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (value) {
                        if (value != null && value != _selectedIntent) {
                          _switchIntent(value);
                        }
                      },
                    ),
                    if (providerIds.length > 1) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String?>(
                        key: const ValueKey('model-stats-provider-dropdown'),
                        initialValue: effectiveProviderFilter,
                        isExpanded: true,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: isVi ? 'Nhà cung cấp' : 'Provider',
                        ),
                        items: [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(isVi ? 'Tất cả' : 'All'),
                          ),
                          for (final id in providerIds)
                            DropdownMenuItem<String?>(
                              value: id,
                              child: Text(
                                ProviderRegistry.byId(id).displayName,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _providerFilter = v),
                      ),
                    ],
                    const SizedBox(height: 14),
                    // Lightweight Ping / Response Check card
                    Card(
                      key: const ValueKey('model-stats-ping-card'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                AlphaIcon(
                                  AlphaIcons.bolt,
                                  size: 18,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isVi
                                        ? 'Kiểm tra phản hồi'
                                        : 'Response Check',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                FilledButton.icon(
                                  key: const ValueKey('model-stats-ping-btn'),
                                  onPressed: (!hasIdleBatchTarget || filtered.isEmpty)
                                      ? null
                                      : () => _runResponseCheck(filtered),
                                  icon: activePingCount > 0
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const AlphaIcon(
                                          AlphaIcons.play,
                                          size: 16,
                                        ),
                                  label: Text(
                                    activePingCount > 0
                                        ? (isVi
                                              ? 'Đang gửi ($activePingCount)'
                                              : 'Pinging ($activePingCount)')
                                        : (isVi ? 'Kiểm tra' : 'Ping'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _compactStatTile(
                                    context,
                                    label: isVi ? 'Phản hồi' : 'Success',
                                    value: totalCalls == 0
                                        ? '—'
                                        : '${overallSuccessPct.round()}%',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _compactStatTile(
                                    context,
                                    label: isVi ? 'Trung bình' : 'Avg time',
                                    value: avgLatencyMs <= 0
                                        ? '—'
                                        : '${avgLatencyMs.round()}ms',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _compactStatTile(
                                    context,
                                    label: isVi ? 'Lượt gọi' : 'Calls',
                                    value: '$totalCalls',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    isVi
                                        ? 'Điểm chuẩn: artificialanalysis.ai • cập nhật theo sử dụng thực tế.'
                                        : 'Baseline: artificialanalysis.ai • adjusts with real usage.',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                if (_switching)
                                  const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.8,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (filtered.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isVi
                                ? 'Chưa có model. Hãy thêm API Key.'
                                : 'No models yet. Add an API Key.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < filtered.length; i++) ...[
                        _buildModelRow(
                          context,
                          filtered[i],
                          i + 1,
                          isVi,
                          statusColors,
                        ),
                        const SizedBox(height: 8),
                      ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _compactStatTile(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModelRow(
    BuildContext context,
    ModelPpEvaluation eval,
    int rank,
    bool isVi,
    AppStatusColors? statusColors,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final gradeColor = switch (eval.grade) {
      PpGrade.s => statusColors?.success ?? colors.primary,
      PpGrade.a => statusColors?.info ?? colors.primary,
      PpGrade.b => statusColors?.warning ?? colors.secondary,
      PpGrade.c => colors.onSurfaceVariant,
    };
    final latency = eval.stats.avgFirstChunkMs > 0
        ? '${eval.stats.avgFirstChunkMs.round()}ms'
        : '—';
    final successPct = eval.stats.totalCalls > 0
        ? '${(eval.stats.successRate * 100).round()}%'
        : '—';
    final isPingingThis = _pingCoordinator.isPinging(eval.model.uniqueKey);
    final lastResult = _pingCoordinator.resultFor(eval.model.uniqueKey);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: gradeColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    eval.gradeLabel,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: gradeColor,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#$rank • ${eval.model.displayName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${eval.model.providerName} • ${_tierLabel(eval.costTier, isVi)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  '${eval.ppScore.round()}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: gradeColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  tooltip: isVi ? 'Kiểm tra phản hồi' : 'Ping model',
                  visualDensity: VisualDensity.compact,
                  onPressed: isPingingThis
                      ? null
                      : () => _runSinglePing(eval.model),
                  icon: isPingingThis
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const AlphaIcon(AlphaIcons.bolt, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (eval.ppScore / 100).clamp(0.0, 1.0),
              minHeight: 5,
              borderRadius: BorderRadius.circular(4),
              color: gradeColor,
              backgroundColor: colors.surfaceContainerHighest,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                Text(
                  '${isVi ? "Gọi" : "Calls"}: ${eval.stats.totalCalls}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  '${isVi ? "Phản hồi" : "OK"}: $successPct',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  '${isVi ? "TB" : "Avg"}: $latency',
                  style: theme.textTheme.bodySmall,
                ),
                if (isPingingThis)
                  Text(
                    isVi ? '• Đang kiểm tra...' : '• Pinging...',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else if (lastResult != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: lastResult.ok
                          ? (statusColors?.success ?? colors.primary)
                                .withValues(alpha: 0.14)
                          : colors.error.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      lastResult.ok
                          ? 'OK • ${lastResult.latencyMs}ms'
                          : (lastResult.errorMessage ??
                                (isVi ? 'Lỗi phản hồi' : 'Failed')),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: lastResult.ok
                            ? (statusColors?.success ?? colors.primary)
                            : colors.error,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
