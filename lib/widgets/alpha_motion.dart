import 'package:flutter/material.dart';

/// Shared motion tokens and lightweight GPU-friendly transition helpers.
/// Every helper automatically collapses to zero duration when
/// `MediaQuery.disableAnimations` is enabled.
abstract final class AlphaMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration page = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 340);
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeIn = Curves.easeInCubic;

  static Duration effective(BuildContext context, Duration duration) {
    final disabled = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return disabled ? Duration.zero : duration;
  }
}

/// Smooth GPU-friendly horizontal slide transition with gentle parallax on the
/// underlying route. Applied globally via [ThemeData.pageTransitionsTheme] so
/// every pushed page in Alpha glides in and back smoothly.
class AlphaSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const AlphaSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final disabled = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disabled) return child;

    final primaryCurve = CurvedAnimation(
      parent: animation,
      curve: AlphaMotion.easeOut,
      reverseCurve: Curves.easeInOutCubic,
    );
    final secondaryCurve = CurvedAnimation(
      parent: secondaryAnimation,
      curve: AlphaMotion.easeOut,
      reverseCurve: Curves.easeInOutCubic,
    );

    final primarySlide = Tween<Offset>(
      begin: const Offset(1.0, 0.0),
      end: Offset.zero,
    ).animate(primaryCurve);
    final primaryFade = Tween<double>(
      begin: 0.9,
      end: 1.0,
    ).animate(primaryCurve);
    final secondaryParallax = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.2, 0.0),
    ).animate(secondaryCurve);
    final secondaryFade = Tween<double>(
      begin: 1.0,
      end: 0.86,
    ).animate(secondaryCurve);

    return ClipRect(
      child: SlideTransition(
        position: secondaryParallax,
        child: FadeTransition(
          opacity: secondaryFade,
          child: SlideTransition(
            position: primarySlide,
            child: FadeTransition(
              opacity: primaryFade,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Directional horizontal slide transition builder for [AnimatedSwitcher].
/// When [forward] is `true`, incoming slides from the right (`+1 → 0`) while
/// outgoing drifts softly left (`0 → -0.22`); when `false`, it reverses.
Widget buildAlphaDirectionalSlide({
  required Widget child,
  required Animation<double> animation,
  required Key incomingKey,
  required bool forward,
  double enterDistance = 1.0,
  double exitParallax = 0.22,
}) {
  final isIncoming = child.key == incomingKey;
  final beginOffset = isIncoming
      ? Offset(forward ? enterDistance : -exitParallax, 0.0)
      : Offset(forward ? -exitParallax : enterDistance, 0.0);
  final curved = CurvedAnimation(
    parent: animation,
    curve: AlphaMotion.easeOut,
    reverseCurve: AlphaMotion.easeIn,
  );
  return ClipRect(
    child: SlideTransition(
      position: Tween<Offset>(begin: beginOffset, end: Offset.zero).animate(
        curved,
      ),
      child: FadeTransition(
        opacity: isIncoming
            ? Tween<double>(begin: 0.85, end: 1.0).animate(curved)
            : curved,
        child: child,
      ),
    ),
  );
}

/// Finite entrance reveal combining fade, subtle slide, and optional scale.
class AlphaReveal extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Offset beginOffset;
  final double beginScale;
  final Curve curve;

  const AlphaReveal({
    super.key,
    required this.child,
    this.duration = AlphaMotion.normal,
    this.beginOffset = const Offset(0, 0.05),
    this.beginScale = 1.0,
    this.curve = AlphaMotion.easeOut,
  });

  @override
  State<AlphaReveal> createState() => _AlphaRevealState();
}

class _AlphaRevealState extends State<AlphaReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _curved;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final effective = AlphaMotion.effective(context, widget.duration);
    _controller.duration = effective;
    if (effective == Duration.zero) {
      _started = true;
      _controller.value = 1.0;
    } else if (!_started) {
      _started = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget result = SlideTransition(
      position: Tween<Offset>(
        begin: widget.beginOffset,
        end: Offset.zero,
      ).animate(_curved),
      child: widget.child,
    );
    if (widget.beginScale != 1.0) {
      result = ScaleTransition(
        scale: Tween<double>(begin: widget.beginScale, end: 1.0).animate(_curved),
        child: result,
      );
    }
    return FadeTransition(opacity: _curved, child: result);
  }
}

/// Smoothly animates height changes when banners, inline editors, or panels
/// open and close.
class AlphaExpand extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final AlignmentGeometry alignment;
  final Curve curve;

  const AlphaExpand({
    super.key,
    required this.child,
    this.duration = AlphaMotion.normal,
    this.alignment = Alignment.topCenter,
    this.curve = AlphaMotion.easeOut,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedSize(
        duration: AlphaMotion.effective(context, duration),
        curve: curve,
        alignment: alignment,
        child: child,
      ),
    );
  }
}

/// Gentle press-down scale micro-interaction (`0.97`).
class AlphaScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const AlphaScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
  });

  @override
  State<AlphaScaleTap> createState() => _AlphaScaleTapState();
}

class _AlphaScaleTapState extends State<AlphaScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: AlphaMotion.effective(context, AlphaMotion.fast),
        curve: AlphaMotion.easeOut,
        child: widget.child,
      ),
    );
  }
}
