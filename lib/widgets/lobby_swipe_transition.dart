import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'alpha_icons.dart';

/// Pull/overscroll edge action wrapper used in two Alpha transitions:
/// - **Lobby (`pullDown = true`):** dragging down past the top edge opens the
///   most recent conversation.
/// - **Conversation (`pullDown = false`):** dragging up past the bottom edge
///   starts a new conversation (returns to lobby).
class EdgePullAction extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final bool pullDown;
  final double threshold;
  final String label;
  final AlphaGlyph icon;
  final VoidCallback onTriggered;

  const EdgePullAction({
    super.key,
    required this.child,
    required this.onTriggered,
    required this.label,
    required this.icon,
    this.enabled = true,
    this.pullDown = true,
    this.threshold = 84.0,
  });

  @override
  State<EdgePullAction> createState() => _EdgePullActionState();
}

class _EdgePullActionState extends State<EdgePullAction> {
  double _distance = 0.0;
  bool _triggeredForGesture = false;
  bool _crossedHaptic = false;

  void _reset() {
    if (_distance == 0.0 && !_triggeredForGesture && !_crossedHaptic) return;
    setState(() {
      _distance = 0.0;
      _triggeredForGesture = false;
      _crossedHaptic = false;
    });
  }

  void _accumulate(double delta) {
    if (!widget.enabled || _triggeredForGesture) return;
    final next = (_distance + delta).clamp(0.0, widget.threshold * 1.6);
    if (next == _distance) return;
    if (next >= widget.threshold && !_crossedHaptic) {
      _crossedHaptic = true;
      HapticFeedback.selectionClick();
    } else if (next < widget.threshold && _crossedHaptic) {
      _crossedHaptic = false;
    }
    setState(() => _distance = next);
  }

  void _release() {
    if (!widget.enabled) {
      _reset();
      return;
    }
    final shouldTrigger = _distance >= widget.threshold && !_triggeredForGesture;
    if (shouldTrigger) {
      _triggeredForGesture = true;
      HapticFeedback.mediumImpact();
      widget.onTriggered();
    }
    _reset();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (!widget.enabled) return false;
    if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      // Pull-down happens when overscroll is negative (past minScrollExtent).
      // Pull-up happens when overscroll is positive (past maxScrollExtent).
      final relevant = widget.pullDown
          ? (notification.overscroll < 0 ? -notification.overscroll : 0.0)
          : (notification.overscroll > 0 ? notification.overscroll : 0.0);
      if (relevant > 0) {
        _accumulate(relevant);
      }
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      // Support BouncingScrollPhysics (iOS/macOS) where overscroll shows up as
      // pixels moving outside [minScrollExtent, maxScrollExtent], and also let
      // clamping drags pull back toward zero before release to cancel.
      final metrics = notification.metrics;
      final outOfBounds = widget.pullDown
          ? (metrics.minScrollExtent - metrics.pixels)
          : (metrics.pixels - metrics.maxScrollExtent);
      if (outOfBounds > 0) {
        if (outOfBounds != _distance) {
          final next = outOfBounds.clamp(0.0, widget.threshold * 1.6);
          if (next >= widget.threshold && !_crossedHaptic) {
            _crossedHaptic = true;
            HapticFeedback.selectionClick();
          } else if (next < widget.threshold && _crossedHaptic) {
            _crossedHaptic = false;
          }
          setState(() => _distance = next);
        }
      } else if (_distance > 0) {
        final delta = notification.scrollDelta ?? 0.0;
        final backPull = widget.pullDown ? delta : -delta;
        if (backPull > 0) {
          final next = (_distance - backPull).clamp(0.0, widget.threshold * 1.6);
          if (next < widget.threshold && _crossedHaptic) {
            _crossedHaptic = false;
          }
          setState(() => _distance = next);
        }
      }
    } else if (notification is ScrollEndNotification) {
      _release();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_distance / widget.threshold).clamp(0.0, 1.0);
    final ready = progress >= 1.0;
    final colors = Theme.of(context).colorScheme;
    final showIndicator = widget.enabled && _distance > 6.0;

    return Listener(
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _reset(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: widget.child,
          ),
          if (showIndicator)
            Positioned(
              left: 0,
              right: 0,
              top: widget.pullDown ? (8.0 + progress * 14.0) : null,
              bottom: widget.pullDown ? null : (8.0 + progress * 14.0),
              child: IgnorePointer(
                child: Center(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 90),
                    opacity: progress.clamp(0.25, 1.0),
                    child: Container(
                      key: ValueKey(
                        widget.pullDown
                            ? 'pull-down-latest-chat-indicator'
                            : 'pull-up-new-chat-indicator',
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: ready
                            ? colors.primaryContainer
                            : colors.surfaceContainerHighest.withValues(
                                alpha: 0.94,
                              ),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: ready
                              ? colors.primary
                              : colors.outlineVariant.withValues(alpha: 0.8),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CircularProgressIndicator(
                                  value: progress,
                                  strokeWidth: 2,
                                  color: ready
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                ),
                                AlphaIcon(
                                  widget.icon,
                                  size: 10,
                                  color: ready
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.label,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: ready
                                      ? colors.onPrimaryContainer
                                      : colors.onSurface,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
