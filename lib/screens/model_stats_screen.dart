import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/app_dependencies.dart';
import '../core/constants.dart';
import '../core/responsive.dart';
import '../core/theme_manager.dart';
import '../models/model_stats.dart';
import '../models/orchestration_plan.dart';
import '../services/api_key_pool_service.dart';
import '../services/atl_service.dart';
import '../services/model_discovery_service.dart';
import '../services/model_stats_service.dart';
import '../services/orchestrator.dart';
import '../widgets/alpha_icons.dart';

/// OpenRouter-inspired Model Statistics & Prompt-aware P/P Leaderboard.
class ModelStatsScreen extends StatefulWidget {
  const ModelStatsScreen({super.key});

  @override
  State<ModelStatsScreen> createState() => _ModelStatsScreenState();
}

class _ModelStatsScreenState extends State<ModelStatsScreen> {
  final _poolService = ApiKeyPoolService();
  final _discovery = ModelDiscoveryService();
  final _statsService = ModelStatsService();
  final _atlService = AtlService();
  final _probeController = TextEditingController(
    text: 'Write a clean Dart function to parse SSE streams and handle retries',
  );

  bool _loading = true;
  bool _evaluating = false;
  int _loadSeq = 0;
  PromptIntent _selectedIntent = PromptIntent.quickChat;
  PromptIntent? _orchestratorOverrideIntent;
  List<AvailableAiModel> _cachedModels = const [];
  List<ModelPpEvaluation> _evaluations = [];
  OrchestrationDecision? _lastDecision;
  String? _providerFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _probeController.dispose();
    _atlService.dispose();
    super.dispose();
  }

  Future<void> _load({
    bool evaluateSample = true,
    bool showSpinner = true,
  }) async {
    final reqId = ++_loadSeq;
    if (showSpinner) {
      setState(() => _loading = true);
    } else {
      setState(() => _evaluating = true);
    }
    try {
      final accounts = await _poolService.loadAccounts();
      final enabled = accounts.where((a) => a.enabled).toList();
      final models = enabled.isEmpty
          ? <AvailableAiModel>[]
          : await _discovery.getModelsForPool(enabled);

      if (evaluateSample && !kIsWeb) {
        final orchestrator = Orchestrator(
          localAi,
          atlService: _atlService,
          statsService: _statsService,
        );
        final decision = await orchestrator.orchestrate(
          userInput: _probeController.text,
          availableModels: models,
          captureMemory: false,
        );
        final effectiveIntent = _orchestratorOverrideIntent ?? decision.intent;
        final ranked = effectiveIntent == decision.intent
            ? decision.rankedModels
            : await _statsService.rankModelsForPrompt(
                models: models,
                intent: effectiveIntent,
              );
        if (!mounted || reqId != _loadSeq) return;
        setState(() {
          _cachedModels = models;
          _lastDecision = decision;
          _selectedIntent = effectiveIntent;
          _evaluations = ranked;
          _loading = false;
          _evaluating = false;
        });
      } else {
        final ranked = await _statsService.rankModelsForPrompt(
          models: models,
          intent: _selectedIntent,
        );
        if (!mounted || reqId != _loadSeq) return;
        setState(() {
          _cachedModels = models;
          _evaluations = ranked;
          _loading = false;
          _evaluating = false;
        });
      }
    } catch (_) {
      if (mounted && reqId == _loadSeq) {
        setState(() {
          _loading = false;
          _evaluating = false;
        });
      }
    }
  }

  Future<void> _switchIntent(
    PromptIntent intent, {
    bool syncOverride = true,
  }) async {
    final reqId = ++_loadSeq;
    setState(() {
      _selectedIntent = intent;
      if (syncOverride) _orchestratorOverrideIntent = intent;
      _evaluating = true;
    });
    final models = _cachedModels;
    if (models.isEmpty) {
      await _load(evaluateSample: false, showSpinner: false);
      return;
    }
    try {
      final ranked = await _statsService.rankModelsForPrompt(
        models: models,
        intent: intent,
      );
      if (!mounted || reqId != _loadSeq) return;
      setState(() {
        _evaluations = ranked;
        _evaluating = false;
      });
    } catch (_) {
      if (mounted && reqId == _loadSeq) {
        setState(() => _evaluating = false);
      }
    }
  }

  Future<void> _clearStats() async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isVi ? 'Xóa toàn bộ thống kê?' : 'Reset model telemetry?'),
        content: Text(
          isVi
              ? 'Số lượt gọi, độ trễ và điểm P/P sẽ được đặt lại về 0.'
              : 'All call counts, latency stats, and P/P history will be cleared.',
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
    if (!mounted) return;
    await _load(evaluateSample: false);
  }

  String _tierLabel(ModelCostTier tier, bool isVi) {
    return switch (tier) {
      ModelCostTier.free => 'Free',
      ModelCostTier.low => isVi ? 'Giá thấp' : 'Low Cost',
      ModelCostTier.medium => isVi ? 'Trung bình' : 'Standard',
      ModelCostTier.high => isVi ? 'Cao cấp' : 'Premium',
    };
  }

  String _intentLabel(PromptIntent intent, bool isVi) {
    return switch (intent) {
      PromptIntent.quickChat => isVi ? 'Chat nhanh' : 'Quick Chat',
      PromptIntent.coding => isVi ? 'Lập trình' : 'Coding',
      PromptIntent.reasoning => isVi ? 'Suy luận' : 'Reasoning',
      PromptIntent.summarization => isVi ? 'Tóm tắt' : 'Summarization',
      PromptIntent.creative => isVi ? 'Sáng tạo' : 'Creative',
      PromptIntent.vision => isVi ? 'Hình ảnh' : 'Vision',
      PromptIntent.longContext => isVi ? 'Ngữ cảnh dài' : 'Long Context',
    };
  }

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
        totalCalls == 0 ? 100.0 : (totalSuccess / totalCalls) * 100.0;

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

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isVi ? 'Thống kê model' : 'Model Analytics',
        ),
        actions: [
          IconButton(
            tooltip: isVi ? 'Làm mới' : 'Refresh',
            onPressed: () => _load(evaluateSample: true),
            icon: const AlphaIcon(AlphaIcons.refresh),
          ),
          IconButton(
            tooltip: isVi ? 'Xóa thống kê' : 'Reset Telemetry',
            onPressed: totalCalls == 0 ? null : _clearStats,
            icon: const AlphaIcon(AlphaIcons.deleteSweep),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Orchestrator Simulation Banner (Native only — Web has no Local AI)
                    if (!kIsWeb) ...[
                      Card(
                        key: const ValueKey('model-stats-local-orchestrator-card'),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AlphaIcon(
                                    AlphaIcons.hub,
                                    color: colors.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      isVi
                                          ? 'AI Local điều phối • ${localAi.isReady ? "${LocalAiConstants.modelName} sẵn sàng" : "Quy tắc cục bộ"}'
                                          : 'Local AI Orchestrator • ${localAi.isReady ? "${LocalAiConstants.modelName} Ready" : "Local Rules"}',
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (_evaluating)
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 460,
                                    child: TextField(
                                      controller: _probeController,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 12,
                                            ),
                                        labelText: isVi
                                            ? 'Thử đánh giá P/P cho prompt bất kỳ'
                                            : 'Simulate P/P routing for a sample prompt',
                                      ),
                                    ),
                                  ),
                                  DropdownButton<PromptIntent?>(
                                    key: const ValueKey(
                                      'model-stats-intent-override-dropdown',
                                    ),
                                    value: _orchestratorOverrideIntent,
                                    underline: const SizedBox.shrink(),
                                    hint: Text(
                                      isVi ? 'Phân loại: Tự động' : 'Intent: Auto',
                                    ),
                                    items: [
                                      DropdownMenuItem<PromptIntent?>(
                                        value: null,
                                        child: Text(
                                          isVi
                                              ? 'Phân loại: Tự động'
                                              : 'Intent: Auto',
                                        ),
                                      ),
                                      for (final intent in PromptIntent.values)
                                        DropdownMenuItem<PromptIntent?>(
                                          value: intent,
                                          child: Text(
                                            _intentLabel(intent, isVi),
                                          ),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      if (value == null) {
                                        setState(
                                          () => _orchestratorOverrideIntent =
                                              null,
                                        );
                                        _load(
                                          evaluateSample: true,
                                          showSpinner: false,
                                        );
                                      } else {
                                        _switchIntent(
                                          value,
                                          syncOverride: true,
                                        );
                                      }
                                    },
                                  ),
                                  FilledButton.icon(
                                    onPressed: _evaluating
                                        ? null
                                        : () => _load(
                                              evaluateSample: true,
                                              showSpinner: false,
                                            ),
                                    icon: const AlphaIcon(
                                      AlphaIcons.bolt,
                                      size: 18,
                                    ),
                                    label: Text(isVi ? 'Chấm P/P' : 'Evaluate'),
                                  ),
                                ],
                              ),
                              if (_lastDecision != null) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Chip(
                                      avatar: const AlphaIcon(
                                        AlphaIcons.category,
                                        size: 16,
                                      ),
                                      label: Text(
                                        '${isVi ? "Phân loại" : "Intent"}: ${_intentLabel(_selectedIntent, isVi)}',
                                      ),
                                    ),
                                    if (_evaluations.isNotEmpty)
                                      Chip(
                                        avatar: AlphaIcon(
                                          AlphaIcons.premium,
                                          size: 16,
                                          color: statusColors?.success ??
                                              colors.primary,
                                        ),
                                        label: Text(
                                          '${isVi ? "P/P cao nhất" : "Best P/P"}: ${_evaluations.first.model.name} (${_evaluations.first.ppScore.round()}/100)',
                                        ),
                                      ),
                                    if (_lastDecision!
                                        .activatedSkillNames.isNotEmpty)
                                      Chip(
                                        avatar: const AlphaIcon(
                                          AlphaIcons.plugin,
                                          size: 16,
                                        ),
                                        label: Text(
                                          'Skills: ${_lastDecision!.activatedSkillNames.join(", ")}',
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
                    ],
                    // KPI Row
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final compact =
                            constraints.maxWidth < AppBreakpoints.compactMax;
                        final kpis = [
                          _kpiCard(
                            context,
                            isVi ? 'Model khả dụng' : 'Usable Models',
                            '${_evaluations.length}',
                            AlphaIcons.memory,
                          ),
                          _kpiCard(
                            context,
                            isVi ? 'Tổng lượt gọi' : 'Total Requests',
                            '$totalCalls',
                            AlphaIcons.stats,
                          ),
                          _kpiCard(
                            context,
                            isVi ? 'Tỷ lệ thành công' : 'Success Rate',
                            '${overallSuccessPct.toStringAsFixed(0)}%',
                            AlphaIcons.verified,
                          ),
                        ];
                        if (compact) {
                          return Column(
                            children: [
                              for (var i = 0; i < kpis.length; i++) ...[
                                kpis[i],
                                if (i < kpis.length - 1)
                                  const SizedBox(height: 8),
                              ],
                            ],
                          );
                        }
                        return Row(
                          children: [
                            for (var i = 0; i < kpis.length; i++) ...[
                              Expanded(child: kpis[i]),
                              if (i < kpis.length - 1)
                                const SizedBox(width: 10),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    // Intent & Provider Filter Strip
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final intent in PromptIntent.values) ...[
                            FilterChip(
                              label: Text(_intentLabel(intent, isVi)),
                              selected: _selectedIntent == intent,
                              onSelected: (_) {
                                _switchIntent(intent, syncOverride: true);
                              },
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (providerIds.length > 1) ...[
                            const SizedBox(width: 8),
                            DropdownButton<String?>(
                              value: effectiveProviderFilter,
                              underline: const SizedBox.shrink(),
                              hint: Text(isVi ? 'Tất cả nhà cung cấp' : 'All'),
                              items: [
                                DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text(isVi ? 'Tất cả nhà cung cấp' : 'All'),
                                ),
                                ...providerIds.map(
                                  (id) => DropdownMenuItem<String?>(
                                    value: id,
                                    child: Text(id),
                                  ),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _providerFilter = v),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isVi
                                ? 'Chưa có model nào được tải. Hãy thêm API key trong cài đặt.'
                                : 'No models discovered yet. Add an API Key in Settings first.',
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

  Widget _kpiCard(
    BuildContext context,
    String title,
    String value,
    AlphaGlyph icon,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: colors.primary.withValues(alpha: 0.14),
              child: AlphaIcon(icon, color: colors.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
                        '${eval.model.providerName} • ${eval.model.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'P/P ${eval.ppScore.round()}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: gradeColor,
                      ),
                    ),
                    Text(
                      eval.costTier.name.toUpperCase(),
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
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
                  '${_tierLabel(eval.costTier, isVi)} • ${_intentLabel(_selectedIntent, isVi)}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  '${isVi ? "Gọi" : "Calls"}: ${eval.stats.totalCalls}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  '${isVi ? "Thành công" : "OK"}: $successPct',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  'TTFT: $latency',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
