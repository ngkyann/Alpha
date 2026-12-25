import 'package:flutter/material.dart';

import '../models/api_key_account.dart';
import '../services/api_key_pool_service.dart';
import 'alpha_icons.dart';
import 'alpha_signature_icons.dart';
import 'api_key_dialogs.dart';

/// Quick manager dialog opened from the top-left `API Key Manager` pill to
/// toggle individual configured API keys on/off or add a new key immediately.
Future<void> showApiKeyManagerDialog(
  BuildContext context, {
  required List<ApiKeyAccount> initialAccounts,
  required Future<void> Function(List<ApiKeyAccount> updated, {bool addedNew})
  onAccountsUpdated,
  VoidCallback? onOpenApiSettings,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ApiKeyManagerDialog(
      initialAccounts: initialAccounts,
      onAccountsUpdated: onAccountsUpdated,
      onOpenApiSettings: onOpenApiSettings,
    ),
  );
}

class _ApiKeyManagerDialog extends StatefulWidget {
  final List<ApiKeyAccount> initialAccounts;
  final Future<void> Function(List<ApiKeyAccount> updated, {bool addedNew})
  onAccountsUpdated;
  final VoidCallback? onOpenApiSettings;

  const _ApiKeyManagerDialog({
    required this.initialAccounts,
    required this.onAccountsUpdated,
    this.onOpenApiSettings,
  });

  @override
  State<_ApiKeyManagerDialog> createState() => _ApiKeyManagerDialogState();
}

class _ApiKeyManagerDialogState extends State<_ApiKeyManagerDialog> {
  late List<ApiKeyAccount> _accounts;
  bool _saving = false;

  bool get _isVi => Localizations.localeOf(context).languageCode == 'vi';

  @override
  void initState() {
    super.initState();
    _accounts = List<ApiKeyAccount>.from(widget.initialAccounts);
  }

  Future<void> _toggleAccount(ApiKeyAccount account, bool enabled) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final updated = [
        for (final item in _accounts)
          item.id == account.id ? item.copyWith(enabled: enabled) : item,
      ];
      await widget.onAccountsUpdated(updated);
      if (!mounted) return;
      setState(() => _accounts = updated);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addKeyDirect() async {
    final created = await showApiKeyEditorDialog(
      context,
      existingAccounts: _accounts,
      nextPriority: _accounts.length,
    );
    if (created == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final updated = ApiKeyPoolService.enforceTwoSlotConstraints([
        ..._accounts,
        created,
      ]);
      await widget.onAccountsUpdated(updated, addedNew: true);
      if (!mounted) return;
      setState(() => _accounts = updated);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final enabledCount = _accounts
        .where((a) => a.enabled && a.hasValidConfiguration)
        .length;

    return AlertDialog(
      key: const ValueKey('api-key-manager-dialog'),
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
      title: Row(
        children: [
          AlphaSignatureIcon.freeKey(size: 20, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _isVi ? 'Quản lý API Key' : 'API Key Manager',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_accounts.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$enabledCount/${_accounts.length}',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          IconButton(
            tooltip: _isVi ? 'Đóng' : 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const AlphaIcon(AlphaIcons.close, size: 18),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: _accounts.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AlphaSignatureIcon.freeKey(
                      size: 36,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isVi
                          ? 'Chưa có API Key nào được thêm.'
                          : 'No API keys configured yet.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _accounts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final account = _accounts[index];
                    final providerName = account.preset.displayName;
                    final title = account.label.trim().isNotEmpty &&
                            account.label.trim() != providerName
                        ? '${account.label.trim()} ($providerName)'
                        : providerName;
                    return Material(
                      color: colors.surfaceContainerHighest.withValues(
                        alpha: account.enabled ? 0.55 : 0.25,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      child: SwitchListTile(
                        key: ValueKey('key-manager-switch-${account.id}'),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        secondary: account.isPaidSlot
                            ? AlphaSignatureIcon.paidKey(
                                size: 19,
                                color: account.enabled
                                    ? const Color(0xFFD97706)
                                    : colors.onSurfaceVariant,
                              )
                            : AlphaSignatureIcon.freeKey(
                                size: 19,
                                color: account.enabled
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                        title: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${account.maskedKey} • ${account.isPaidSlot ? "PAID" : "General"}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        value: account.enabled,
                        onChanged: _saving
                            ? null
                            : (v) => _toggleAccount(account, v),
                      ),
                    );
                  },
                ),
              ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        if (widget.onOpenApiSettings != null)
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              widget.onOpenApiSettings!();
            },
            child: Text(_isVi ? 'Cài đặt API' : 'API Settings'),
          )
        else
          const SizedBox.shrink(),
        FilledButton.icon(
          key: const ValueKey('key-manager-add-btn'),
          onPressed: _saving ? null : _addKeyDirect,
          icon: const AlphaIcon(AlphaIcons.add, size: 17),
          label: Text(_isVi ? 'Thêm API Key' : 'Add API Key'),
        ),
      ],
    );
  }
}
