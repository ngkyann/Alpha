import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import '../services/api_key_pool_service.dart';
import 'alpha_icons.dart';
import 'api_key_guide_sheet.dart';

/// Opens a responsive dialog to add or edit a single API key / provider entry.
Future<ApiKeyAccount?> showApiKeyEditorDialog(
  BuildContext context, {
  ApiKeyAccount? existing,
  String? initialProviderId,
  KeyTierSlot initialSlot = KeyTierSlot.general,
  List<ApiKeyAccount> existingAccounts = const [],
  required int nextPriority,
}) {
  return showDialog<ApiKeyAccount>(
    context: context,
    builder: (_) => _ApiKeyEditorDialog(
      existing: existing,
      initialProviderId: initialProviderId,
      initialSlot: initialSlot,
      existingAccounts: existingAccounts,
      nextPriority: nextPriority,
    ),
  );
}

class _ApiKeyEditorDialog extends StatefulWidget {
  final ApiKeyAccount? existing;
  final String? initialProviderId;
  final KeyTierSlot initialSlot;
  final List<ApiKeyAccount> existingAccounts;
  final int nextPriority;

  const _ApiKeyEditorDialog({
    this.existing,
    this.initialProviderId,
    required this.initialSlot,
    required this.existingAccounts,
    required this.nextPriority,
  });

  @override
  State<_ApiKeyEditorDialog> createState() => _ApiKeyEditorDialogState();
}

class _ApiKeyEditorDialogState extends State<_ApiKeyEditorDialog> {
  static const _uuid = Uuid();

  late String _providerId;
  late KeyTierSlot _tierSlot;
  late final TextEditingController _labelController;
  late final TextEditingController _keyController;
  late final TextEditingController _urlController;
  late final TextEditingController _customModelsController;

  bool _obscure = true;
  bool _providerManuallyPicked = false;
  String? _detectedHintProvider;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _providerId =
        existing?.providerId ??
        widget.initialProviderId ??
        ProviderRegistry.googleId;
    _tierSlot = existing?.tierSlot ?? widget.initialSlot;
    _providerManuallyPicked =
        existing != null || widget.initialProviderId != null;
    _labelController = TextEditingController(text: existing?.label ?? '');
    _keyController = TextEditingController(text: existing?.apiKey ?? '');
    _urlController = TextEditingController(
      text: existing?.baseUrlOverride ?? '',
    );
    _customModelsController = TextEditingController(
      text: existing?.customModelIds.join(', ') ?? '',
    );
  }

  @override
  void dispose() {
    _labelController.dispose();
    _keyController.dispose();
    _urlController.dispose();
    _customModelsController.dispose();
    super.dispose();
  }

  void _onKeyChanged(String value) {
    final detected = ProviderRegistry.detectFromApiKey(value);
    setState(() {
      _errorText = null;
      _detectedHintProvider = detected?.displayName;
      if (!_providerManuallyPicked && detected != null) {
        _providerId = detected.id;
      }
    });
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final preset = ProviderRegistry.byId(_providerId);
    final apiKey = _keyController.text.trim();
    final urlOverride = _urlController.text.trim();

    if (preset.requiresApiKey && apiKey.isEmpty) {
      setState(() => _errorText = l10n.apiKeyAndUrlRequired);
      return;
    }
    if (preset.requiresBaseUrl && urlOverride.isEmpty) {
      setState(() => _errorText = l10n.apiKeyAndUrlRequired);
      return;
    }

    final customModels = _customModelsController.text
        .split(RegExp(r'[\n,]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);

    final labelText = _labelController.text.trim();
    final label = labelText.isNotEmpty ? labelText : preset.displayName;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    final result = ApiKeyAccount(
      id: widget.existing?.id ?? _uuid.v4(),
      providerId: _providerId,
      label: label,
      apiKey: apiKey,
      baseUrlOverride: urlOverride.isEmpty
          ? null
          : ProviderRegistry.normalizeOpenAiBaseUrl(urlOverride),
      tierSlot: _tierSlot,
      enabled: widget.existing?.enabled ?? true,
      priority: widget.existing?.priority ?? widget.nextPriority,
      customModelIds: customModels,
      createdAt:
          widget.existing?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
    );

    final slotError = ApiKeyPoolService.validateSlotMutation(
      existingAccounts: widget.existingAccounts,
      candidate: result,
      isVietnamese: isVi,
    );
    if (slotError != null) {
      setState(() => _errorText = slotError);
      return;
    }

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColors = theme.extension<AppStatusColors>();
    final preset = ProviderRegistry.byId(_providerId);
    final hasSlot1 = ApiKeyPoolService.hasGeneralSlotKey(
      widget.existingAccounts,
      _providerId,
      excludingAccountId: widget.existing?.id,
    );

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      title: Row(
        children: [
          Expanded(
            child: Text(widget.existing == null ? l10n.addApiKey : l10n.editKey),
          ),
          if (preset.hasOnlinePortal)
            IconButton(
              tooltip: Localizations.localeOf(context).languageCode == 'vi'
                  ? 'Hướng dẫn lấy API Key'
                  : 'How to get API Key',
              onPressed: () => showProviderQuickGuideDialog(context, preset),
              icon: const AlphaIcon(AlphaIcons.help, size: 20),
            ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.provider, style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ProviderRegistry.presets.map((item) {
                  final selected = item.id == _providerId;
                  return ChoiceChip(
                    label: Text(item.displayName),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _providerId = item.id;
                        _providerManuallyPicked = true;
                        _errorText = null;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _keyController,
                obscureText: _obscure,
                onChanged: _onKeyChanged,
                decoration: InputDecoration(
                  labelText: l10n.apiKey,
                  hintText: l10n.apiKeyHint,
                  errorText: _errorText,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? l10n.showApiKey : l10n.hideApiKey,
                    icon: AlphaIcon(
                      _obscure ? AlphaIcons.eye : AlphaIcons.eyeOff,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              if (_detectedHintProvider != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    AlphaIcon(
                      AlphaIcons.wand,
                      size: 15,
                      color: statusColors?.success ?? colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.autoDetectedProvider(_detectedHintProvider!),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: statusColors?.success ?? colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Text(
                isVi ? 'Ngăn API key' : 'API Key Slot',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              SegmentedButton<KeyTierSlot>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: KeyTierSlot.general,
                    label: Text(isVi ? 'Ngăn 1' : 'Slot 1'),
                  ),
                  ButtonSegment(
                    value: KeyTierSlot.paidOnly,
                    label: Text(isVi ? 'Ngăn 2 • chỉ Paid' : 'Slot 2 • Paid Only'),
                  ),
                ],
                selected: {_tierSlot},
                onSelectionChanged: (selection) {
                  setState(() {
                    _tierSlot = selection.first;
                    _errorText = null;
                  });
                },
              ),
              const SizedBox(height: 6),
              Text(
                _tierSlot == KeyTierSlot.paidOnly
                    ? (hasSlot1
                          ? (isVi
                                ? 'Chỉ nhập API key trả phí. AI Local sẽ ưu tiên ngăn 2 khi phát hiện thông tin cá nhân/nhạy cảm.'
                                : 'PAID API keys only. Local AI prioritizes Slot 2 for personal or sensitive prompts.')
                          : (isVi
                                ? 'Ngăn 1 của ${preset.displayName} hiện đang trống — hãy thêm ít nhất 1 key vào ngăn 1 trước.'
                                : 'Slot 1 for ${preset.displayName} is empty — add at least 1 key in Slot 1 first.'))
                    : (isVi
                          ? 'Ngăn 1 bắt buộc có đầu tiên; nhận cả key Free lẫn Paid (dùng ưu tiên cho prompt bình thường).'
                          : 'Slot 1 is required first and accepts any Free or Paid key for standard prompts.'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _tierSlot == KeyTierSlot.paidOnly && !hasSlot1
                      ? colors.error
                      : colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _labelController,
                decoration: InputDecoration(
                  labelText: l10n.keyLabel,
                  hintText: l10n.keyLabelHint,
                ),
              ),
              const SizedBox(height: 10),
              if (preset.requiresBaseUrl) ...[
                TextField(
                  controller: _urlController,
                  decoration: InputDecoration(
                    labelText: l10n.baseUrl,
                    hintText: l10n.baseUrlHint,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _customModelsController,
                  decoration: InputDecoration(
                    labelText: l10n.customModelsLabel,
                    hintText: l10n.customModelsHint,
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    AlphaIcon(
                      AlphaIcons.checkCircle,
                      size: 16,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.noUrlRequiredHint,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(top: 6),
                  title: Text(
                    l10n.advancedOptional,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  children: [
                    TextField(
                      controller: _urlController,
                      decoration: InputDecoration(
                        labelText: l10n.baseUrlOptional,
                        hintText: preset.defaultBaseUrl,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _customModelsController,
                      decoration: InputDecoration(
                        labelText: l10n.customModelsLabel,
                        hintText: l10n.customModelsHint,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.save)),
      ],
    );
  }
}
