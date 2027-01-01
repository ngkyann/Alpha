import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_dependencies.dart';
import '../core/constants.dart';
import '../models/chat_message.dart';
import '../services/ai_exceptions.dart';
import '../services/ai_manager.dart';
import '../services/ai_rotation_manager.dart';
import '../services/api_key_pool_service.dart';
import '../services/floating_bubble_controller.dart';
import '../services/settings_service.dart';
import 'alpha_icons.dart';
import 'alpha_motion.dart';
import 'alpha_signature_icons.dart';

/// Floating AI chat bubble overlay implementing the 3-step state machine:
/// `tucked` (after 5s idle, dimmed ~45% and half-tucked to edge) ->
/// Tap 1: `awake` (full brightness, resets 5s timer) ->
/// Tap 2: `expanded` (mini chat card connected to Alpha's active AI route).
class FloatingChatBubble extends StatefulWidget {
  final FloatingBubbleController controller;

  const FloatingChatBubble({
    super.key,
    required this.controller,
  });

  @override
  State<FloatingChatBubble> createState() => _FloatingChatBubbleState();
}

class _FloatingChatBubbleState extends State<FloatingChatBubble>
    with SingleTickerProviderStateMixin {
  // 500ms kLongPressTimeout + 4500ms ring animation = 5.0s total hold time.
  static const Duration _holdDisableDuration = Duration(milliseconds: 4500);
  final _inputController = TextEditingController();
  final _settings = SettingsService();
  final _poolService = ApiKeyPoolService();
  final List<ChatMessage> _miniMessages = [];

  late final AnimationController _holdController = AnimationController(
    vsync: this,
    duration: _holdDisableDuration,
  )..addStatusListener(_onHoldStatus);

  double? _dragLeft;
  double? _dragTop;
  bool _sending = false;
  bool _isHolding = false;
  StreamSubscription<String>? _sub;
  Completer<void>? _activeCompleter;

  void _onHoldStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _isHolding) {
      _isHolding = false;
      HapticFeedback.heavyImpact();
      widget.controller.dismiss();
      unawaited(_settings.saveBubbleEnabled(false));
      if (mounted) {
        final isVi = Localizations.localeOf(context).languageCode == 'vi';
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              isVi ? 'Đã tắt bong bóng chat.' : 'Bubble disabled.',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _startHoldTimer() {
    if (_isHolding || widget.controller.isDragging) return;
    setState(() => _isHolding = true);
    _holdController.forward(from: 0);
  }

  void _cancelHoldTimer() {
    if (!_isHolding && _holdController.value == 0) return;
    setState(() => _isHolding = false);
    _holdController.reset();
  }

  @override
  void dispose() {
    _holdController.removeStatusListener(_onHoldStatus);
    _holdController.dispose();
    unawaited(_sub?.cancel());
    _sub = null;
    final c = _activeCompleter;
    if (c != null && !c.isCompleted) c.complete();
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _sendMiniPrompt() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _sending) return;
    _inputController.clear();

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final userMsg = ChatMessage(role: ChatRole.user, content: text);
    final assistantMsg = ChatMessage(role: ChatRole.assistant, content: '');
    setState(() {
      _sending = true;
      _miniMessages
        ..add(userMsg)
        ..add(assistantMsg);
    });

    final idx = _miniMessages.length - 1;
    try {
      final accounts = await _poolService.loadAccounts();
      final modeStr = await _settings.getAiMode();
      final manualModel = await _settings.getManualModel();
      final manualProvider = await _settings.getManualProviderId();
      final strategy = await _poolService.loadRotationStrategy();
      if (!mounted) return;
      final useOffline = !kIsWeb && modeStr == AiConstants.offlineMode;
      final isManual =
          !useOffline &&
          modeStr == AiConstants.manualMode &&
          manualModel != null &&
          manualModel.isNotEmpty;

      final hasKey = useOffline
          ? true
          : (isManual && manualProvider != null && manualProvider.isNotEmpty)
          ? ApiKeyPoolService.hasProviderConfigured(accounts, manualProvider)
          : ApiKeyPoolService.hasAutoEligibleApiKey(accounts);

      if (!hasKey) {
        if (!mounted) return;
        setState(() {
          _miniMessages[idx] = _miniMessages[idx].copyWith(
            content: isVi
                ? (isManual && manualProvider != null
                      ? 'Thiếu API key hợp lệ cho $manualProvider. Hãy kiểm tra trong Cài đặt.'
                      : 'Chưa có API key hợp lệ. Hãy thêm API key trong Cài đặt.')
                : (isManual && manualProvider != null
                      ? 'Missing valid API key for $manualProvider. Please check Settings.'
                      : 'No valid API key configured. Please add one in Settings.'),
          );
          _sending = false;
        });
        return;
      }

      final manager = AiRotationManager(
        accounts: accounts,
        mode: useOffline
            ? AiMode.offline
            : (modeStr == AiConstants.manualMode &&
                      manualModel != null &&
                      manualModel.isNotEmpty)
            ? AiMode.manual
            : AiMode.auto,
        manualModel: manualModel,
        manualProviderId: manualProvider,
        strategy: strategy,
        localService: useOffline ? localAi : null,
      );

      final completer = Completer<void>();
      _activeCompleter = completer;
      try {
        _sub = manager
            .sendStream(_miniMessages.sublist(0, idx))
            .listen(
              (chunk) {
                if (!mounted) return;
                setState(() {
                  _miniMessages[idx] = _miniMessages[idx].copyWith(
                    content: _miniMessages[idx].content + chunk,
                  );
                });
              },
              onError: (Object err) {
                if (mounted) {
                  final safeErr = AiErrorClassifier.redactSecrets(err.toString());
                  setState(() {
                    _miniMessages[idx] = _miniMessages[idx].copyWith(
                      content: isVi ? 'Lỗi: $safeErr' : 'Error: $safeErr',
                    );
                  });
                }
                if (!completer.isCompleted) completer.complete();
              },
              onDone: () {
                if (!completer.isCompleted) completer.complete();
              },
            );
        await completer.future;
      } finally {
        manager.activeRoute.dispose();
        if (identical(_activeCompleter, completer)) _activeCompleter = null;
      }
    } catch (e) {
      if (mounted && idx < _miniMessages.length) {
        final safeErr = AiErrorClassifier.redactSecrets(e.toString());
        setState(() {
          _miniMessages[idx] = _miniMessages[idx].copyWith(
            content: isVi ? 'Lỗi: $safeErr' : 'Error: $safeErr',
          );
        });
      }
    } finally {
      _sub = null;
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        if (!ctrl.enabled || ctrl.nativeOverlayActive || ctrl.appInForeground) {
          return const SizedBox.shrink();
        }

        final size = MediaQuery.sizeOf(context);
        final isVi = Localizations.localeOf(context).languageCode == 'vi';
        final colors = Theme.of(context).colorScheme;
        const bubbleSize = 56.0;
        final isTucked = ctrl.state == BubbleVisualState.tucked;
        final isExpanded = ctrl.state == BubbleVisualState.expanded;

        final tuckedOffset = ctrl.edge == BubbleEdge.right
            ? bubbleSize * 0.45
            : -bubbleSize * 0.45;
        final double defaultLeft = ctrl.edge == BubbleEdge.right
            ? size.width - bubbleSize - 10 + (isTucked ? tuckedOffset : 0.0)
            : 10.0 + (isTucked ? tuckedOffset : 0.0);
        final double defaultTop = (size.height * ctrl.yFraction)
            .clamp(
              48.0,
              (size.height - bubbleSize - 64)
                  .clamp(48.0, double.infinity)
                  .toDouble(),
            )
            .toDouble();

        final bubbleLeft = ctrl.isDragging && _dragLeft != null
            ? _dragLeft!
            : defaultLeft;
        final bubbleTop = ctrl.isDragging && _dragTop != null
            ? _dragTop!
            : defaultTop;

        final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
        final maxAvailable = (size.height - viewInsetsBottom - 48.0).clamp(
          0.0,
          size.height,
        );
        final miniWidth = (size.width - 28).clamp(
          size.width < 268 ? size.width : 240.0,
          size.width < 340 ? size.width : 340.0,
        );
        final miniHeight = (maxAvailable * 0.65).clamp(
          maxAvailable < 180.0 ? maxAvailable : 180.0,
          maxAvailable.clamp(0.0, 420.0),
        );
        final miniBottom = (24.0 + viewInsetsBottom).clamp(
          0.0,
          (size.height - miniHeight - 16.0).clamp(0.0, size.height),
        );
        final animDuration = AlphaMotion.effective(
          context,
          const Duration(milliseconds: 220),
        );

        return Stack(
          children: [
            // Dismiss zone shown only while dragging the bubble.
            if (ctrl.isDragging)
              Positioned(
                bottom: 24,
                left: 0,
                right: 0,
                child: Center(
                  child: AnimatedContainer(
                    key: const ValueKey('bubble-dismiss-zone'),
                    duration: AlphaMotion.effective(
                      context,
                      const Duration(milliseconds: 140),
                    ),
                    width: ctrl.overDismissZone ? 64 : 52,
                    height: ctrl.overDismissZone ? 64 : 52,
                    decoration: BoxDecoration(
                      color: ctrl.overDismissZone
                          ? colors.error
                          : colors.surfaceContainerHighest.withValues(
                              alpha: 0.92,
                            ),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ctrl.overDismissZone
                            ? colors.onError
                            : colors.outline,
                      ),
                    ),
                    child: AlphaIcon(
                      AlphaIcons.close,
                      color: ctrl.overDismissZone
                          ? colors.onError
                          : colors.onSurface,
                    ),
                  ),
                ),
              ),

            // Expanded mini chat window.
            if (isExpanded)
              Positioned(
                right: 14,
                bottom: miniBottom,
                width: miniWidth,
                height: miniHeight,
                child: AlphaReveal(
                  duration: AlphaMotion.normal,
                  beginOffset: const Offset(0, 0.05),
                  beginScale: 0.94,
                  child: Material(
                  key: const ValueKey('bubble-mini-chat'),
                  elevation: 12,
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        color: colors.primaryContainer,
                        child: Row(
                          children: [
                            AlphaSignatureIcon.autoAi(
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isVi ? 'Alpha nhanh' : 'Alpha Mini',
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            IconButton(
                              key: const ValueKey('bubble-collapse-btn'),
                              tooltip: isVi ? 'Thu gọn' : 'Collapse',
                              visualDensity: VisualDensity.compact,
                              onPressed: ctrl.collapse,
                              icon: const AlphaIcon(
                                AlphaIcons.chevronDown,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              tooltip: isVi ? 'Đóng bong bóng' : 'Hide bubble',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                ctrl.dismiss();
                                unawaited(_settings.saveBubbleEnabled(false));
                              },
                              icon: const AlphaIcon(AlphaIcons.close, size: 18),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _miniMessages.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    isVi
                                        ? 'Hỏi nhanh Alpha bất cứ điều gì...'
                                        : 'Ask Alpha anything quickly...',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(10),
                                itemCount: _miniMessages.length,
                                itemBuilder: (_, i) {
                                  final m = _miniMessages[i];
                                  final isUser = m.role == ChatRole.user;
                                  return Align(
                                    alignment: isUser
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: GestureDetector(
                                      onLongPress: m.content.isEmpty
                                          ? null
                                          : () {
                                              Clipboard.setData(
                                                ClipboardData(text: m.content),
                                              );
                                            },
                                      child: Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isUser
                                              ? colors.primaryContainer
                                              : colors.surfaceContainerLow,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          m.content.isEmpty && _sending
                                              ? '...'
                                              : m.content,
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 6, 8, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const ValueKey('bubble-mini-input'),
                                controller: _inputController,
                                onSubmitted: (_) => _sendMiniPrompt(),
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: isVi
                                      ? 'Nhập câu hỏi...'
                                      : 'Type message...',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton.filled(
                              key: const ValueKey('bubble-mini-send'),
                              onPressed: _sending ? null : _sendMiniPrompt,
                              icon: const AlphaSignatureIcon.send(size: 18),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ),

            // Floating draggable bubble (hidden while expanded so it stays clean).
            if (!isExpanded)
              AnimatedPositioned(
                duration: ctrl.isDragging ? Duration.zero : animDuration,
                curve: Curves.easeOutCubic,
                left: bubbleLeft,
                top: bubbleTop,
                child: AnimatedOpacity(
                  key: const ValueKey('floating-bubble-opacity'),
                  duration: animDuration,
                  opacity: isTucked ? 0.45 : 1.0,
                  child: GestureDetector(
                    key: const ValueKey('floating-bubble-head'),
                    onTap: () {
                      _cancelHoldTimer();
                      ctrl.handleTap();
                    },
                    onLongPressStart: (_) => _startHoldTimer(),
                    onLongPressEnd: (_) => _cancelHoldTimer(),
                    onLongPressCancel: _cancelHoldTimer,
                    onPanCancel: () {
                      _cancelHoldTimer();
                      if (!ctrl.isDragging) return;
                      final curLeft = _dragLeft ?? defaultLeft;
                      final snapped =
                          curLeft + bubbleSize / 2 < size.width / 2
                          ? BubbleEdge.left
                          : BubbleEdge.right;
                      _dragLeft = null;
                      _dragTop = null;
                      ctrl.endDrag(snappedEdge: snapped, shouldDismiss: false);
                    },
                    onPanStart: (_) {
                      _cancelHoldTimer();
                      _dragLeft = defaultLeft;
                      _dragTop = defaultTop;
                      ctrl.startDrag();
                    },
                    onPanUpdate: (details) {
                      final maxLeft = (size.width - bubbleSize)
                          .clamp(0.0, double.infinity)
                          .toDouble();
                      final maxTop = (size.height - bubbleSize - 16)
                          .clamp(24.0, double.infinity)
                          .toDouble();
                      final nextLeft = ((_dragLeft ?? defaultLeft) +
                              details.delta.dx)
                          .clamp(0.0, maxLeft)
                          .toDouble();
                      final nextTop = ((_dragTop ?? defaultTop) +
                              details.delta.dy)
                          .clamp(24.0, maxTop)
                          .toDouble();
                      _dragLeft = nextLeft;
                      _dragTop = nextTop;
                      final overDismiss = nextTop > size.height - 132 &&
                          (nextLeft + bubbleSize / 2 - size.width / 2).abs() <
                              64;
                      ctrl.updateDrag(
                        yFraction: nextTop / size.height,
                        overDismissZone: overDismiss,
                      );
                    },
                    onPanEnd: (_) {
                      final curLeft = _dragLeft ?? defaultLeft;
                      final snapped =
                          curLeft + bubbleSize / 2 < size.width / 2
                          ? BubbleEdge.left
                          : BubbleEdge.right;
                      final shouldDismiss = ctrl.overDismissZone;
                      _dragLeft = null;
                      _dragTop = null;
                      ctrl.endDrag(
                        snappedEdge: snapped,
                        shouldDismiss: shouldDismiss,
                      );
                      if (shouldDismiss) {
                        unawaited(_settings.saveBubbleEnabled(false));
                      }
                    },
                    child: SizedBox(
                      width: bubbleSize,
                      height: bubbleSize,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Material(
                            elevation: isTucked ? 3 : 8,
                            shape: const CircleBorder(),
                            color: const Color(0xFF0A0A14),
                            clipBehavior: Clip.antiAlias,
                            child: SizedBox(
                              width: bubbleSize,
                              height: bubbleSize,
                              child: ClipOval(
                                child: Transform.scale(
                                  scale: 1.24,
                                  child: Image.asset(
                                    'assets/images/alpha_logo.png',
                                    width: bubbleSize,
                                    height: bubbleSize,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Center(
                                      child: AlphaSignatureIcon.chatBubble(
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_isHolding)
                            IgnorePointer(
                              child: AnimatedBuilder(
                                animation: _holdController,
                                builder: (_, _) => SizedBox(
                                  width: bubbleSize,
                                  height: bubbleSize,
                                  child: CircularProgressIndicator(
                                    key: const ValueKey(
                                      'bubble-hold-disable-ring',
                                    ),
                                    value: _holdController.value,
                                    strokeWidth: 3.5,
                                    color: colors.error,
                                    backgroundColor: colors.error.withValues(
                                      alpha: 0.25,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
