import 'package:flutter/material.dart';

import '../core/responsive.dart';
import '../l10n/app_localizations.dart';
import '../models/ai_generation_config.dart';
import '../services/typing_smoother.dart';
import 'alpha_icons.dart';
import 'alpha_signature_icons.dart';

/// Opens the adaptive AI Controls sheet (BottomSheet on phone, Dialog on PC/tablet).
Future<AiGenerationConfig?> showAiControlsSheet(
  BuildContext context, {
  required AiGenerationConfig current,
  required bool isDevMode,
}) {
  final isCompact = AppBreakpoints.isCompact(context);
  if (isCompact) {
    return showModalBottomSheet<AiGenerationConfig>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: isDevMode ? 0.86 : 0.56,
        child: _AiControlsBody(
          current: current,
          isDevMode: isDevMode,
          isDialog: false,
        ),
      ),
    );
  }

  return showDialog<AiGenerationConfig>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
        child: _AiControlsBody(
          current: current,
          isDevMode: isDevMode,
          isDialog: true,
        ),
      ),
    ),
  );
}

class _AiControlsBody extends StatefulWidget {
  final AiGenerationConfig current;
  final bool isDevMode;
  final bool isDialog;

  const _AiControlsBody({
    required this.current,
    required this.isDevMode,
    required this.isDialog,
  });

  @override
  State<_AiControlsBody> createState() => _AiControlsBodyState();
}

class _AiControlsBodyState extends State<_AiControlsBody> {
  static const int _maxCustomContextLimit = 1000000;
  static const int _minCustomContextLimit = 1024;
  late AiGenerationConfig _config;
  late final TextEditingController _contextLimitController;

  @override
  void initState() {
    super.initState();
    _config = widget.current;
    _contextLimitController = TextEditingController(
      text: _config.contextLimit?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _contextLimitController.dispose();
    super.dispose();
  }

  static int? _parseContextLimit(String raw) {
    final clean = raw.trim().toLowerCase().replaceAll(',', '').replaceAll('_', '').replaceAll(' ', '');
    if (clean.isEmpty) return null;
    if (clean.endsWith('m')) {
      final n = double.tryParse(clean.substring(0, clean.length - 1));
      if (n == null || !n.isFinite || n <= 0) return null;
      return (n * 1000000).round().clamp(
        _minCustomContextLimit,
        _maxCustomContextLimit,
      );
    }
    if (clean.endsWith('k')) {
      final n = double.tryParse(clean.substring(0, clean.length - 1));
      if (n == null || !n.isFinite || n <= 0) return null;
      return (n * 1000).round().clamp(
        _minCustomContextLimit,
        _maxCustomContextLimit,
      );
    }
    final parsed = int.tryParse(clean);
    if (parsed == null) return null;
    return parsed.clamp(_minCustomContextLimit, _maxCustomContextLimit);
  }

  void _setContextLimit(int? value) {
    setState(() {
      if (value == null) {
        _config = _config.copyWith(clearContextLimit: true);
        _contextLimitController.text = '';
      } else {
        final clamped = value.clamp(
          _minCustomContextLimit,
          _maxCustomContextLimit,
        );
        _config = _config.copyWith(
          preset: AiGenerationPreset.custom,
          contextLimit: clamped,
        );
        _contextLimitController.text = '$clamped';
      }
    });
  }

  void _applyPreset(AiGenerationPreset preset) {
    setState(() {
      _config = AiGenerationConfig.fromPreset(
        preset,
        reasoningMode: _config.reasoningMode,
        webSearchMode: _config.webSearchMode,
        contextLimit: _config.contextLimit,
        maxOutputTokens: _config.maxOutputTokens,
        typingSpeedCps: _config.typingSpeedCps,
      );
    });
  }

  void _resetAll() {
    setState(() {
      _config = AiGenerationConfig.balanced;
      _contextLimitController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    final presets = <(AiGenerationPreset, String, AlphaGlyph)>[
      (
        AiGenerationPreset.balanced,
        isVi ? 'Cân bằng' : 'Balanced',
        AlphaIcons.balance,
      ),
      (
        AiGenerationPreset.precise,
        isVi ? 'Chính xác' : 'Precise',
        AlphaIcons.target,
      ),
      (
        AiGenerationPreset.creative,
        isVi ? 'Sáng tạo' : 'Creative',
        AlphaIcons.wand,
      ),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        widget.isDialog ? 18 : 6,
        20,
        widget.isDialog ? 16 : 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AlphaSignatureIcon.aiControls(size: 20, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isVi ? 'Điều chỉnh AI' : 'AI Controls',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('ai-controls-reset'),
                onPressed: _resetAll,
                child: Text(isVi ? 'Đặt lại' : 'Reset'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isVi ? 'Cơ bản' : 'Basic',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (preset, label, icon) in presets)
                        ChoiceChip(
                          key: ValueKey('ai-preset-${preset.name}'),
                          avatar: AlphaIcon(icon, size: 16),
                          label: Text(label),
                          selected: _config.preset == preset,
                          onSelected: (_) => _applyPreset(preset),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    key: const ValueKey('ai-controls-reasoning'),
                    contentPadding: EdgeInsets.zero,
                    secondary: const AlphaIcon(AlphaIcons.reasoning),
                    title: Text(
                      isVi ? 'Chế độ suy luận' : 'Reasoning Mode',
                    ),
                    value: _config.reasoningMode,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(reasoningMode: value),
                    ),
                  ),
                  SwitchListTile(
                    key: const ValueKey('ai-controls-web-search'),
                    contentPadding: EdgeInsets.zero,
                    secondary: const AlphaIcon(AlphaIcons.webSearch),
                    title: Text(
                      isVi ? 'Chế độ duyệt web' : 'Web Search Mode',
                    ),
                    value: _config.webSearchMode,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(webSearchMode: value),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isVi ? 'Tốc độ nhả chữ' : 'Typing Speed',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final (speedPreset, label) in [
                        (
                          TypingSpeedPreset.slow,
                          isVi ? 'Chậm' : 'Slow',
                        ),
                        (
                          TypingSpeedPreset.normal,
                          isVi ? 'Vừa' : 'Normal',
                        ),
                        (
                          TypingSpeedPreset.fast,
                          isVi ? 'Nhanh' : 'Fast',
                        ),
                      ])
                        ChoiceChip(
                          key: ValueKey('typing-speed-${speedPreset.name}'),
                          label: Text(label),
                          selected:
                              TypingSmoother.presetForCps(
                                _config.typingSpeedCps,
                              ) ==
                              speedPreset,
                          onSelected: (_) => setState(
                            () => _config = _config.copyWith(
                              typingSpeedCps: speedPreset.charsPerSecond,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (widget.isDevMode) ...[
                    const Divider(height: 22),
                    Text(
                      key: const ValueKey('ai-controls-advanced-header'),
                      isVi ? 'Nâng cao' : 'Advanced',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _SliderRow(
                      key: const ValueKey('typing-speed-slider-row'),
                      label: isVi
                          ? 'Tốc độ nhả chữ (${TypingSmoother.minSpeedCps}–${TypingSmoother.maxSpeedCps})'
                          : 'Typing Speed (${TypingSmoother.minSpeedCps}–${TypingSmoother.maxSpeedCps})',
                      valueLabel: '${_config.typingSpeedCps} ${isVi ? "kt/s" : "cps"}',
                      value: _config.typingSpeedCps.toDouble(),
                      min: TypingSmoother.minSpeedCps.toDouble(),
                      max: TypingSmoother.maxSpeedCps.toDouble(),
                      divisions:
                          (TypingSmoother.maxSpeedCps -
                              TypingSmoother.minSpeedCps) ~/
                          10,
                      isActive:
                          _config.typingSpeedCps !=
                          TypingSmoother.defaultSpeedCps,
                      sliderKey: const ValueKey('typing-speed-slider'),
                      onChanged: (v) => setState(
                        () => _config = _config.copyWith(
                          typingSpeedCps: TypingSmoother.clampSpeedCps(
                            v.round(),
                          ),
                        ),
                      ),
                      onClear: () => setState(
                        () => _config = _config.copyWith(
                          typingSpeedCps: TypingSmoother.defaultSpeedCps,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _SliderRow(
                      label: 'Temperature (T)',
                      valueLabel: _config.temperature == null
                          ? (isVi ? 'Mặc định' : 'Default')
                          : _config.temperature!.toStringAsFixed(2),
                      value: _config.temperature ?? 0.7,
                      min: 0.0,
                      max: 2.0,
                      divisions: 40,
                      isActive: _config.temperature != null,
                      onChanged: (v) => setState(
                        () => _config = _config.copyWith(
                          preset: AiGenerationPreset.custom,
                          temperature: double.parse(v.toStringAsFixed(2)),
                        ),
                      ),
                      onClear: () => setState(
                        () => _config = _config.copyWith(
                          clearTemperature: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _SliderRow(
                      label: 'Top-P (P)',
                      valueLabel: _config.topP == null
                          ? (isVi ? 'Mặc định' : 'Default')
                          : _config.topP!.toStringAsFixed(2),
                      value: _config.topP ?? 0.9,
                      min: 0.0,
                      max: 1.0,
                      divisions: 20,
                      isActive: _config.topP != null,
                      onChanged: (v) => setState(
                        () => _config = _config.copyWith(
                          preset: AiGenerationPreset.custom,
                          topP: double.parse(v.toStringAsFixed(2)),
                        ),
                      ),
                      onClear: () => setState(
                        () => _config = _config.copyWith(clearTopP: true),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _SliderRow(
                      label: 'Top-K (K)',
                      valueLabel: _config.topK == null
                          ? (isVi ? 'Mặc định' : 'Default')
                          : '${_config.topK}',
                      value: (_config.topK ?? 40).toDouble(),
                      min: 1,
                      max: 100,
                      divisions: 99,
                      isActive: _config.topK != null,
                      onChanged: (v) => setState(
                        () => _config = _config.copyWith(
                          preset: AiGenerationPreset.custom,
                          topK: v.round(),
                        ),
                      ),
                      onClear: () => setState(
                        () => _config = _config.copyWith(clearTopK: true),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isVi ? 'Max output tokens' : 'Max Output Tokens',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: Text(isVi ? 'Mặc định' : 'Default'),
                          selected: _config.maxOutputTokens == null,
                          onSelected: (_) => setState(
                            () => _config = _config.copyWith(
                              clearMaxOutputTokens: true,
                            ),
                          ),
                        ),
                        for (final tokens in const [512, 1024, 2048, 4096, 8192])
                          ChoiceChip(
                            label: Text('$tokens'),
                            selected: _config.maxOutputTokens == tokens,
                            onSelected: (_) => setState(
                              () => _config = _config.copyWith(
                                preset: AiGenerationPreset.custom,
                                maxOutputTokens: tokens,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isVi ? 'Giới hạn ngữ cảnh' : 'Context Limit',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: Text(isVi ? 'Mặc định' : 'Default'),
                          selected: _config.contextLimit == null,
                          onSelected: (_) => _setContextLimit(null),
                        ),
                        for (final (limit, label) in const [
                          (8192, '8K'),
                          (16384, '16K'),
                          (32768, '32K'),
                          (65536, '64K'),
                          (131072, '128K'),
                          (262144, '256K'),
                          (524288, '512K'),
                          (1000000, '1M'),
                        ])
                          ChoiceChip(
                            key: ValueKey('context-limit-chip-$limit'),
                            label: Text(label),
                            selected: _config.contextLimit == limit,
                            onSelected: (_) => _setContextLimit(limit),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('context-limit-custom-field'),
                            controller: _contextLimitController,
                            keyboardType: TextInputType.text,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: isVi
                                  ? 'Tùy chỉnh (1K–1M)'
                                  : 'Custom (1K–1M)',
                              hintText: '200000 / 512k / 1m',
                            ),
                            onSubmitted: (raw) =>
                                _setContextLimit(_parseContextLimit(raw)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          key: const ValueKey('context-limit-apply-btn'),
                          onPressed: () => _setContextLimit(
                            _parseContextLimit(_contextLimitController.text),
                          ),
                          child: Text(isVi ? 'Đặt' : 'Set'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('ai-controls-apply'),
                onPressed: () {
                  final raw = _contextLimitController.text.trim();
                  final nextConfig = raw.isEmpty
                      ? _config.copyWith(clearContextLimit: true)
                      : (_parseContextLimit(raw) != null
                            ? _config.copyWith(
                                preset: AiGenerationPreset.custom,
                                contextLimit: _parseContextLimit(raw),
                              )
                            : _config);
                  Navigator.pop(context, nextConfig.normalized());
                },
                child: Text(l10n.apply),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final bool isActive;
  final Key? sliderKey;
  final ValueChanged<double> onChanged;
  final VoidCallback onClear;

  const _SliderRow({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.isActive,
    this.sliderKey,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              valueLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (isActive)
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                tooltip: Localizations.localeOf(context).languageCode == 'vi'
                    ? 'Về mặc định'
                    : 'Reset',
                icon: const AlphaIcon(AlphaIcons.close, size: 16),
                onPressed: onClear,
              ),
          ],
        ),
        Slider(
          key: sliderKey,
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
