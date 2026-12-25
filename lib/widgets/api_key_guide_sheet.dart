import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/ai_provider_preset.dart';
import 'alpha_icons.dart';

/// Opens a simple, beginner-friendly 3-step API Key setup guide with direct portal link.
Future<void> showProviderQuickGuideDialog(
  BuildContext context,
  AiProviderPreset preset, {
  VoidCallback? onAddKeyNow,
}) {
  final isVi = Localizations.localeOf(context).languageCode == 'vi';
  final steps = preset.quickGuideSteps(isVietnamese: isVi);
  final theme = Theme.of(context);
  final colors = theme.colorScheme;

  Future<void> openPortal() async {
    final url = preset.apiKeyPortalUrl;
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi ? 'Không mở được trình duyệt: $url' : 'Could not open $url',
          ),
        ),
      );
    }
  }

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Row(
        children: [
          Expanded(
            child: Text(
              isVi
                  ? 'Cách lấy API key ${preset.displayName}'
                  : 'How to Get a ${preset.displayName} API Key',
            ),
          ),
          if (preset.hasFreeTier)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isVi ? 'Có Free' : 'Free Tier',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final step in steps) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(step, style: theme.textTheme.bodyMedium),
                ),
              ],
              if (!preset.requiresBaseUrl)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      AlphaIcon(AlphaIcons.linkOff, size: 16, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isVi
                              ? 'Không cần nhập URL — Alpha tự cấu hình endpoint chuẩn.'
                              : 'No URL required — Alpha configures the endpoint automatically.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(isVi ? 'Đóng' : 'Close'),
        ),
        if (preset.hasOnlinePortal)
          OutlinedButton.icon(
            onPressed: openPortal,
            icon: const AlphaIcon(AlphaIcons.openInNew, size: 16),
            label: Text(isVi ? 'Mở trang lấy key' : 'Open Key Page'),
          ),
        if (onAddKeyNow != null)
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onAddKeyNow();
            },
            child: Text(isVi ? 'Dán key ngay' : 'Paste Key Now'),
          ),
      ],
    ),
  );
}
