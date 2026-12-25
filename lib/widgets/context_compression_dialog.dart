import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/responsive.dart';
import '../services/context_compression_service.dart';
import 'alpha_signature_icons.dart';

class ContextCompressionChoice {
  final bool compress;
  final int keepLastPrompts;

  const ContextCompressionChoice({
    required this.compress,
    required this.keepLastPrompts,
  });
}

/// Interactive dialog / bottom sheet asking whether to compress heavy context
/// and letting the user choose how many recent prompts to keep verbatim (<= 10%).
Future<ContextCompressionChoice?> showContextCompressionDialog(
  BuildContext context, {
  required ContextCompressionStatus status,
}) {
  final isCompact = AppBreakpoints.isCompact(context);
  if (isCompact) {
    return showModalBottomSheet<ContextCompressionChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ContextCompressionContent(status: status, isSheet: true),
    );
  }
  return showDialog<ContextCompressionChoice>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: _ContextCompressionContent(status: status, isSheet: false),
      ),
    ),
  );
}

class _ContextCompressionContent extends StatefulWidget {
  final ContextCompressionStatus status;
  final bool isSheet;

  const _ContextCompressionContent({
    required this.status,
    required this.isSheet,
  });

  @override
  State<_ContextCompressionContent> createState() =>
      _ContextCompressionContentState();
}

class _ContextCompressionContentState extends State<_ContextCompressionContent> {
  late int _keepCount;

  @override
  void initState() {
    super.initState();
    _keepCount = math.max(1, widget.status.maxKeepPrompts);
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final maxKeep = math.max(1, widget.status.maxKeepPrompts);
    final ratio = widget.status.ratio.clamp(0.0, 1.0);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        widget.isSheet ? 6 : 20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: colors.primaryContainer,
                child: AlphaSignatureIcon.compress(color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isVi ? 'Ngữ cảnh đang khá nặng' : 'Context Window Getting Heavy',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      isVi
                          ? 'Ước tính ${widget.status.estimatedTokens} / ${widget.status.budgetTokens} tokens (${widget.status.percent}%)'
                          : 'Estimated ${widget.status.estimatedTokens} / ${widget.status.budgetTokens} tokens (${widget.status.percent}%)',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              color: ratio >= 0.85 ? colors.error : colors.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isVi
                ? 'Bạn có muốn nén các tin nhắn cũ thành bản tóm tắt để AI tiếp tục chính xác và đỡ tốn token không?'
                : 'Compress older turns into a summary so the AI stays accurate and saves tokens?',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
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
                    Expanded(
                      child: Text(
                        isVi
                            ? 'Giữ nguyên prompt gần nhất'
                            : 'Keep Recent Prompts Verbatim',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$_keepCount / $maxKeep',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  isVi
                      ? 'Tối đa 10% của ${widget.status.activeUserPrompts} prompt đã nhắn (= $maxKeep prompt).'
                      : 'Capped at 10% of ${widget.status.activeUserPrompts} sent prompts (= $maxKeep max).',
                  style: theme.textTheme.bodySmall,
                ),
                if (maxKeep > 1)
                  Slider(
                    value: _keepCount.toDouble(),
                    min: 1,
                    max: maxKeep.toDouble(),
                    divisions: maxKeep - 1,
                    label: '$_keepCount',
                    onChanged: (v) => setState(() => _keepCount = v.round()),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isVi
                ? 'Nếu chọn tiếp tục không nén, bạn vẫn chat bình thường nhưng AI có thể quên phần đầu cuộc hội thoại khi vượt giới hạn model.'
                : 'If you decline, you can keep chatting normally, though the model may forget earlier messages.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(
                  const ContextCompressionChoice(
                    compress: false,
                    keepLastPrompts: 0,
                  ),
                ),
                child: Text(
                  isVi ? 'Không nén, chat tiếp' : 'Skip & Keep Chatting',
                ),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(
                  ContextCompressionChoice(
                    compress: true,
                    keepLastPrompts: _keepCount,
                  ),
                ),
                icon: const AlphaSignatureIcon.compress(size: 18),
                label: Text(isVi ? 'Nén ngữ cảnh' : 'Compress Now'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
