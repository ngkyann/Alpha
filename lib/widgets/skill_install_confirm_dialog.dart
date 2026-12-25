import 'package:flutter/material.dart';

import '../services/agent_tool_service.dart';
import 'alpha_icons.dart';

/// Mandatory security confirmation card shown before Alpha saves any skill
/// downloaded by the agent tool loop into SQLite (prevents prompt injection).
Future<bool> showSkillInstallConfirmDialog(
  BuildContext context, {
  required PendingSkillInstall pending,
}) async {
  final isVi = Localizations.localeOf(context).languageCode == 'vi';
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          AlphaIcon(
            AlphaIcons.shieldCheck,
            color: Theme.of(ctx).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isVi ? 'Xác nhận cài đặt skill' : 'Confirm Skill Installation',
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${pending.name} (/${pending.slug})',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                pending.description,
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              SelectableText(
                isVi
                    ? 'Nguồn: ${pending.sourceUrl}'
                    : 'Source: ${pending.sourceUrl}',
                style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  isVi ? 'Xem trước nội dung SKILL.md' : 'Preview SKILL.md',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                children: [
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 220),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        pending.rawMarkdown,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                isVi
                    ? 'Chỉ cài đặt skill từ nguồn bạn tin cậy để tránh mã chỉ dẫn độc hại.'
                    : 'Only install skills from trusted sources to avoid prompt injection.',
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.error,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('skill-confirm-cancel'),
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(isVi ? 'Từ chối' : 'Cancel'),
        ),
        FilledButton.icon(
          key: const ValueKey('skill-confirm-install'),
          onPressed: () => Navigator.of(ctx).pop(true),
          icon: const AlphaIcon(AlphaIcons.downloadDone, size: 18),
          label: Text(isVi ? 'Cài đặt skill' : 'Install Skill'),
        ),
      ],
    ),
  );
  return result == true;
}
