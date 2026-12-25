import 'package:flutter/material.dart';

import '../models/conversation.dart';
import 'alpha_icons.dart';
import 'animated_hourglass_icon.dart';

/// Compact status banner for active or pending 24h temporary conversations.
/// Switches to an amber warning tint when less than 3 hours remain.
class TemporaryChatBanner extends StatelessWidget {
  final Conversation? conversation;
  final bool isPending;
  final DateTime now;
  final VoidCallback? onExtendOneDay;
  final VoidCallback? onConvertPermanent;

  const TemporaryChatBanner({
    super.key,
    required this.conversation,
    required this.isPending,
    required this.now,
    this.onExtendOneDay,
    this.onConvertPermanent,
  });

  static const Color warningAmber = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    final conv = conversation;
    if (!isPending && (conv == null || !conv.isTemporary)) {
      return const SizedBox.shrink();
    }

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final expiringSoon = !isPending && conv != null && conv.isExpiringSoonAt(now);
    final canExtend = !isPending && conv != null && conv.canExtendOn(now);
    final remainingLabel = !isPending && conv != null
        ? conv.formatRemainingTimeAt(now, isVi: isVi)
        : (isVi ? '24h' : '24h');

    final accentColor = expiringSoon ? warningAmber : colors.primary;
    final bgColor = expiringSoon
        ? warningAmber.withValues(alpha: isDark ? 0.18 : 0.11)
        : colors.primaryContainer.withValues(alpha: isDark ? 0.25 : 0.45);
    final borderColor = expiringSoon
        ? warningAmber.withValues(alpha: 0.45)
        : colors.primary.withValues(alpha: 0.22);

    final statusText = isPending
        ? (isVi
              ? 'Trò chuyện tạm thời • Tự xóa sau 24 giờ kể từ tin nhắn đầu tiên'
              : 'Temporary chat • Auto-deletes 24h after the first message')
        : (expiringSoon
              ? (isVi
                    ? 'Sắp hết hạn • Còn $remainingLabel'
                    : 'Expiring soon • $remainingLabel left')
              : (isVi
                    ? 'Tự xóa sau $remainingLabel'
                    : 'Auto-deletes in $remainingLabel'));

    return Container(
      key: const ValueKey('temp-chat-banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedHourglassIcon(
                active: true,
                size: 16,
                activeColor: accentColor,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  statusText,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: expiringSoon
                        ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E))
                        : colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (!isPending && conv != null)
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  key: const ValueKey('temp-chat-extend-btn'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    foregroundColor: accentColor,
                  ),
                  onPressed: canExtend ? onExtendOneDay : null,
                  icon: AlphaIcon(
                    canExtend
                        ? AlphaIcons.moreTime
                        : AlphaIcons.check,
                    size: 15,
                  ),
                  label: Text(
                    canExtend
                        ? (isVi ? 'Gia hạn +1 ngày' : 'Extend +1 day')
                        : (isVi ? 'Đã gia hạn hôm nay' : 'Extended today'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('temp-chat-keep-btn'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: onConvertPermanent,
                  icon: const AlphaIcon(AlphaIcons.infinity, size: 15),
                  label: Text(
                    isVi ? 'Giữ vĩnh viễn' : 'Keep permanently',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
