import 'package:flutter/material.dart';

import '../core/theme_manager.dart';
import '../models/api_key_account.dart';
import '../services/api_key_pool_service.dart';
import 'alpha_icons.dart';
import 'alpha_motion.dart';
import 'alpha_signature_icons.dart';
import 'api_key_dialogs.dart';

/// Animated TopBar trigger pill for opening the quick API Key Manager dialog.
class ApiKeyManagerButton extends StatefulWidget {
  final int enabledCount;
  final int totalCount;
  final VoidCallback onTap;

  const ApiKeyManagerButton({
    super.key,
    required this.enabledCount,
    required this.totalCount,
    required this.onTap,
  });

  @override
  State<ApiKeyManagerButton> createState() => _ApiKeyManagerButtonState();
}

class _ApiKeyManagerButtonState extends State<ApiKeyManagerButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final radius = visual.buttonRadius.clamp(6.0, 999.0);
    final scale = _pressed ? 0.96 : (_hovered ? 1.02 : 1.0);
    final hasKeys = widget.totalCount > 0;
    final label = hasKeys
        ? '${isVi ? "Quản lý API Key" : "API Key Manager"} (${widget.enabledCount}/${widget.totalCount})'
        : (isVi ? 'Quản lý API Key' : 'API Key Manager');

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: AnimatedScale(
        scale: scale,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: _hovered
                ? colors.primary.withValues(alpha: 0.12)
                : colors.surfaceContainerHighest.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: _hovered
                  ? colors.primary.withValues(alpha: 0.55)
                  : colors.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('topbar-api-key-manager-btn'),
              onTap: widget.onTap,
              onTapDown: (_) => setState(() => _pressed = true),
              onTapUp: (_) => setState(() => _pressed = false),
              onTapCancel: () => setState(() => _pressed = false),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AlphaSignatureIcon.freeKey(
                      size: 16,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 220),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: _hovered ? colors.primary : colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    AnimatedSlide(
                      offset: _hovered ? const Offset(0, 0.14) : Offset.zero,
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      child: AlphaIcon(
                        AlphaIcons.chevronDown,
                        size: 16,
                        color: _hovered
                            ? colors.primary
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

/// Quick centered manager dialog opened from the top-left `API Key Manager`
/// pill to toggle individual configured API keys on/off or add a new key.
Future<void> showApiKeyManagerDialog(
  BuildContext context, {
  required List<ApiKeyAccount> initialAccounts,
  required Future<void> Function(List<ApiKeyAccount> updated, {bool addedNew})
  onAccountsUpdated,
  VoidCallback? onOpenApiSettings,
}) {
  final isVi = Localizations.localeOf(context).languageCode == 'vi';
  return showGeneralDialog<void>(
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
          scale: Tween<double>(begin: 0.93, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (_, _, _) => SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _ApiKeyManagerDialog(
            initialAccounts: initialAccounts,
            onAccountsUpdated: onAccountsUpdated,
            onOpenApiSettings: onOpenApiSettings,
          ),
        ),
      ),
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
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final dialogRadius = visual.dialogRadius.clamp(10.0, 28.0);
    final enabledCount = _accounts
        .where((a) => a.enabled && a.hasValidConfiguration)
        .length;

    return Material(
      key: const ValueKey('api-key-manager-dialog'),
      color: colors.surface,
      elevation: 16,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dialogRadius),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                    child: AlphaSignatureIcon.freeKey(
                      size: 20,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _isVi ? 'Quản lý API Key' : 'API Key Manager',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_accounts.isNotEmpty) ...[
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: enabledCount > 0
                            ? colors.primary.withValues(alpha: 0.14)
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: enabledCount > 0
                              ? colors.primary.withValues(alpha: 0.35)
                              : colors.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        '$enabledCount/${_accounts.length}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: enabledCount > 0
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  IconButton(
                    tooltip: _isVi ? 'Đóng' : 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const AlphaIcon(AlphaIcons.close, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_accounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest.withValues(
                            alpha: 0.6,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: AlphaSignatureIcon.freeKey(
                          size: 26,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _isVi ? 'Chưa có API Key.' : 'No API keys yet.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _accounts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final account = _accounts[index];
                      return _KeyAccountTile(
                        account: account,
                        saving: _saving,
                        onToggle: (v) => _toggleAccount(account, v),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeyAccountTile extends StatefulWidget {
  final ApiKeyAccount account;
  final bool saving;
  final ValueChanged<bool> onToggle;

  const _KeyAccountTile({
    required this.account,
    required this.saving,
    required this.onToggle,
  });

  @override
  State<_KeyAccountTile> createState() => _KeyAccountTileState();
}

class _KeyAccountTileState extends State<_KeyAccountTile> {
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
    final account = widget.account;
    final providerName = account.preset.displayName;
    final title =
        account.label.trim().isNotEmpty && account.label.trim() != providerName
        ? '${account.label.trim()} ($providerName)'
        : providerName;
    final enabled = account.enabled;
    final slotLabel = account.isPaidSlot ? 'API Key Paid' : 'API Key';

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: _hovered
              ? colors.primary.withValues(alpha: enabled ? 0.10 : 0.06)
              : (enabled
                    ? colors.surfaceContainerLow
                    : colors.surfaceContainerHighest.withValues(alpha: 0.30)),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: _hovered
                ? colors.primary.withValues(alpha: 0.48)
                : (enabled
                      ? colors.primary.withValues(alpha: 0.25)
                      : colors.outlineVariant.withValues(alpha: 0.55)),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.saving ? null : () => widget.onToggle(!enabled),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: duration,
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: enabled
                          ? colors.primary.withValues(
                              alpha: _hovered ? 0.22 : 0.12,
                            )
                          : colors.surfaceContainerHighest.withValues(
                              alpha: 0.7,
                            ),
                      borderRadius: BorderRadius.circular(
                        visual.iconBtnRadius.clamp(4.0, 12.0),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: account.isPaidSlot
                        ? AlphaSignatureIcon.paidKey(
                            size: 18,
                            color: enabled
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          )
                        : AlphaSignatureIcon.freeKey(
                            size: 18,
                            color: enabled
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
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
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: enabled
                                ? colors.onSurface
                                : colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${account.maskedKey} • $slotLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    key: ValueKey('key-manager-switch-${account.id}'),
                    value: enabled,
                    onChanged: widget.saving ? null : widget.onToggle,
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
