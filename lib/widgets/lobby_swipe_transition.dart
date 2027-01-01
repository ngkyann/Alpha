import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'alpha_icons.dart';

/// Pull/overscroll edge action wrapper used in two Alpha transitions:
/// - **Lobby (`pullDown = true`):** dragging down past the top edge opens the
///   most recent conversation.
/// - **Conversation (`pullDown = false`):** dragging up past the bottom edge
///   starts a new conversation (returns to lobby).
///
/// The child content physically follows the drag with smooth rubber-band
/// resistance and springs back on release. Dragging back below [threshold]
/// before releasing cleanly cancels the action.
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
    this.threshold = 150.0,
  });

  @override
  State<EdgePullAction> createState() => _EdgePullActionState();
}

class _EdgePullActionState extends State<EdgePullAction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _snapController;
  double _snapFrom = 0.0;

  /// Raw accumulated pull distance past the scroll edge (in logical pixels).
  double _rawPull = 0.0;

  /// Currently rendered pull distance (equals `_rawPull` during drag, and
  /// eases smoothly back to `0` when released).
  double _displayPull = 0.0;

  /// True when the underlying scroll physics is already translating pixels out
  /// of bounds (e.g. `BouncingScrollPhysics`), so we avoid double-translating.
  bool _usesNativeBounce = false;

  bool _triggeredForGesture = false;
  bool _crossedHaptic = false;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        final t = Curves.easeOutCubic.transform(_snapController.value);
        final next = _snapFrom * (1.0 - t);
        if (mounted) {
          setState(() => _displayPull = next);
        }
      });
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  void _updateHaptic(double next) {
    if (next >= widget.threshold && !_crossedHaptic) {
      _crossedHaptic = true;
      HapticFeedback.selectionClick();
    } else if (next < widget.threshold && _crossedHaptic) {
      _crossedHaptic = false;
    }
  }

  void _setRawPull(double next, {required bool nativeBounce}) {
    if (!widget.enabled || _triggeredForGesture) return;
    final clamped = next < 0.0 ? 0.0 : next;
    if (clamped == _rawPull && nativeBounce == _usesNativeBounce) return;
    if (_snapController.isAnimating) {
      _snapController.stop();
    }
    _updateHaptic(clamped);
    setState(() {
      _rawPull = clamped;
      _displayPull = clamped;
      _usesNativeBounce = nativeBounce;
    });
  }

  void _animateBackToZero() {
    final start = _displayPull;
    _rawPull = 0.0;
    _crossedHaptic = false;
    _triggeredForGesture = false;
    if (start <= 0.5) {
      if (_displayPull != 0.0 || _usesNativeBounce) {
        setState(() {
          _displayPull = 0.0;
          _usesNativeBounce = false;
        });
      }
      return;
    }
    _snapFrom = start;
    _snapController.forward(from: 0.0);
  }

  void _cancelImmediately() {
    _snapController.stop();
    _animateBackToZero();
  }

  void _release() {
    if (!widget.enabled) {
      _animateBackToZero();
      return;
    }
    if (_rawPull <= 0.0) {
      if (_triggeredForGesture) {
        _triggeredForGesture = false;
      }
      return;
    }
    final shouldTrigger = _rawPull >= widget.threshold && !_triggeredForGesture;
    if (shouldTrigger) {
      _triggeredForGesture = true;
      HapticFeedback.mediumImpact();
      widget.onTriggered();
    }
    _animateBackToZero();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (!widget.enabled) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _triggeredForGesture = false;
      _usesNativeBounce = false;
      if (_snapController.isAnimating) {
        _snapController.stop();
      }
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      // Signed delta in the direction of the edge action:
      // - pullDown: overscroll < 0 pulls further down (+), > 0 pulls back up (-).
      // - pullUp:   overscroll > 0 pulls further up (+),   < 0 pulls back down (-).
      final signed = widget.pullDown
          ? -notification.overscroll
          : notification.overscroll;
      if (signed > 0 || _rawPull > 0) {
        _setRawPull(_rawPull + signed, nativeBounce: false);
      }
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      final metrics = notification.metrics;
      final outOfBounds = widget.pullDown
          ? (metrics.minScrollExtent - metrics.pixels)
          : (metrics.pixels - metrics.maxScrollExtent);
      if (outOfBounds > 0) {
        // BouncingScrollPhysics already translates the scrollable content.
        _setRawPull(outOfBounds, nativeBounce: true);
      } else if (_rawPull > 0) {
        // Clamping drag moved back inside scroll bounds: subtract reverse delta
        // so the user can smoothly cancel before releasing.
        final delta = notification.scrollDelta ?? 0.0;
        final backPull = widget.pullDown ? delta : -delta;
        if (backPull > 0) {
          _setRawPull(_rawPull - backPull, nativeBounce: false);
        }
      }
    } else if (notification is ScrollEndNotification) {
      _release();
    }
    return false;
  }

  double _rubberBandOffset(double raw) {
    if (raw <= 0.0) return 0.0;
    final t = widget.threshold;
    if (raw <= t) {
      return raw * 0.78;
    }
    final extra = raw - t;
    return (t * 0.78) + (extra * 0.25).clamp(0.0, 56.0);
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_displayPull / widget.threshold).clamp(0.0, 1.0);
    final ready = _rawPull >= widget.threshold;
    final visualOffset = _usesNativeBounce
        ? 0.0
        : _rubberBandOffset(_displayPull);
    final signedY = widget.pullDown ? visualOffset : -visualOffset;
    final colors = Theme.of(context).colorScheme;
    final showIndicator = widget.enabled && _displayPull > 8.0;
    final indicatorInset = ((visualOffset - 36.0) * 0.5).clamp(6.0, 54.0);

    return Listener(
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _cancelImmediately(),
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _onScrollNotification,
              child: Transform.translate(
                key: ValueKey(
                  widget.pullDown
                      ? 'pull-down-content-offset'
                      : 'pull-up-content-offset',
                ),
                offset: Offset(0, signedY),
                child: widget.child,
              ),
            ),
            if (showIndicator)
              Positioned(
                left: 0,
                right: 0,
                top: widget.pullDown ? indicatorInset : null,
                bottom: widget.pullDown ? null : indicatorInset,
                child: IgnorePointer(
                  child: Center(
                    child: Opacity(
                      opacity: (progress * 1.15).clamp(0.2, 1.0),
                      child: Transform.scale(
                        scale: 0.9 + (progress * 0.1),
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
                                  : colors.outlineVariant.withValues(
                                      alpha: 0.8,
                                    ),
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
                                      ready ? AlphaIcons.check : widget.icon,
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
              ),
          ],
        ),
      ),
    );
  }
}
