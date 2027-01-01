import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'alpha_signature_icons.dart';

/// Multi-state animated Send / Stop button for the Composer:
/// - **Idle:** calm resting surface with subtle focus breathe.
/// - **Typing / Ready:** smooth pop-in to theme accent, soft radiating pulse
///   halo, and a playful upward micro-nudge each time the user types.
/// - **Send launch:** crisp tactile squish, expanding shockwave ring, and
///   kinetic glyph launch-up + fresh rise-in.
/// - **Generating (Stop):** smooth morph to error tint with a revolving
///   progress arc around the button and gentle breathing stop square.
///
/// Honors `MediaQuery.disableAnimations` and adapts corner radius to the
/// active theme's visual identity (`filledButtonTheme`).
class AnimatedSendButton extends StatefulWidget {
  final bool canSubmit;
  final bool isGenerating;
  final bool isFocused;
  final Color accentColor;
  final Color foregroundColor;
  final String tooltip;
  final int typingRevision;
  final int launchRevision;
  final double borderRadius;
  final VoidCallback? onPressed;

  const AnimatedSendButton({
    super.key,
    required this.canSubmit,
    required this.isGenerating,
    required this.isFocused,
    required this.accentColor,
    required this.foregroundColor,
    required this.tooltip,
    required this.typingRevision,
    required this.launchRevision,
    required this.borderRadius,
    required this.onPressed,
  });

  @override
  State<AnimatedSendButton> createState() => _AnimatedSendButtonState();
}

class _AnimatedSendButtonState extends State<AnimatedSendButton>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController;
  late final AnimationController _nudgeController;
  late final AnimationController _launchController;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _nudgeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _launchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAmbientLoop();
  }

  @override
  void didUpdateWidget(covariant AnimatedSendButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncAmbientLoop();

    if (!disableAnim &&
        widget.canSubmit &&
        !widget.isGenerating &&
        widget.typingRevision != oldWidget.typingRevision) {
      _nudgeController.forward(from: 0.0);
    }

    if (!disableAnim && widget.launchRevision != oldWidget.launchRevision) {
      _launchController.forward(from: 0.0);
    }
  }

  void _syncAmbientLoop() {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldLoop =
        !disableAnim &&
        (widget.isGenerating || widget.canSubmit || widget.isFocused);
    if (shouldLoop) {
      if (!_ambientController.isAnimating) {
        _ambientController.repeat();
      }
    } else if (_ambientController.isAnimating) {
      _ambientController.stop();
      _ambientController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _ambientController.dispose();
    _nudgeController.dispose();
    _launchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final active = widget.isGenerating || widget.canSubmit;
    final bgColor = widget.isGenerating
        ? colors.error
        : widget.canSubmit
        ? widget.accentColor
        : colors.surfaceContainerHighest;
    final fgColor = widget.isGenerating
        ? colors.onError
        : widget.canSubmit
        ? widget.foregroundColor
        : colors.onSurfaceVariant;
    final ringColor = widget.isGenerating ? colors.error : widget.accentColor;

    final targetScale = _pressed && active
        ? 0.90
        : (_hovered && active ? 1.06 : 1.0);
    final clampedRadius = widget.borderRadius.clamp(4.0, 21.0);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: RepaintBoundary(
          child: SizedBox(
            width: 44,
            height: 44,
            child: AnimatedBuilder(
              animation: Listenable.merge([
                _ambientController,
                _nudgeController,
                _launchController,
              ]),
              builder: (context, _) {
                final ambient = _ambientController.value;
                final launch = _launchController.value;
                final isLaunching = _launchController.isAnimating && launch > 0;
                final nudgeT = _nudgeController.value;
                final nudgeWave = math.sin(nudgeT * math.pi);

                // Button squish on launch: 1 -> 0.88 -> 1.08 -> 1.0
                double launchScale = 1.0;
                if (isLaunching) {
                  if (launch < 0.25) {
                    launchScale = 1.0 - (launch / 0.25) * 0.12;
                  } else if (launch < 0.6) {
                    launchScale = 0.88 + ((launch - 0.25) / 0.35) * 0.20;
                  } else {
                    launchScale = 1.08 - ((launch - 0.6) / 0.4) * 0.08;
                  }
                }

                // Ready/typing soft breathing pulse
                final pulseWave = 0.5 - 0.5 * math.cos(ambient * math.pi * 2);

                // Kinetic send icon offset + opacity during launch
                double glyphDy = -nudgeWave * 2.6;
                double glyphOpacity = 1.0;
                if (isLaunching && !widget.isGenerating) {
                  if (launch < 0.48) {
                    final p = Curves.easeInCubic.transform(launch / 0.48);
                    glyphDy = -24.0 * p;
                    glyphOpacity = (1.0 - p).clamp(0.0, 1.0);
                  } else {
                    final p = Curves.easeOutCubic.transform(
                      (launch - 0.48) / 0.52,
                    );
                    glyphDy = 18.0 * (1.0 - p);
                    glyphOpacity = p.clamp(0.0, 1.0);
                  }
                }

                final stopBreath = widget.isGenerating && !disableAnim
                    ? (0.90 + 0.12 * pulseWave)
                    : 1.0;

                return Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    // Soft radiating halo while typing/ready (or subtle focus breathe when idle).
                    if (!disableAnim && (widget.canSubmit || widget.isFocused))
                      IgnorePointer(
                        child: CustomPaint(
                          size: const Size(44, 44),
                          painter: _SendHaloPainter(
                            color: ringColor,
                            radius: clampedRadius,
                            progress: ambient,
                            active: widget.canSubmit && !widget.isGenerating,
                            focusedIdle:
                                !widget.canSubmit &&
                                !widget.isGenerating &&
                                widget.isFocused,
                          ),
                        ),
                      ),

                    // Expanding shockwave ring triggered at Send launch.
                    if (isLaunching)
                      IgnorePointer(
                        child: CustomPaint(
                          size: const Size(44, 44),
                          painter: _LaunchRipplePainter(
                            color: widget.accentColor,
                            radius: clampedRadius,
                            progress: launch,
                          ),
                        ),
                      ),

                    // Revolving progress arc around the Stop button while generating.
                    if (widget.isGenerating && !disableAnim)
                      IgnorePointer(
                        child: CustomPaint(
                          size: const Size(44, 44),
                          painter: _GeneratingArcPainter(
                            color: colors.error,
                            progress: ambient,
                          ),
                        ),
                      ),

                    // Main tactile button surface.
                    AnimatedScale(
                      scale: targetScale * launchScale,
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 140),
                      curve: Curves.easeOutCubic,
                      child: AnimatedContainer(
                        duration: disableAnim
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(clampedRadius),
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color: ringColor.withValues(
                                      alpha: widget.isGenerating
                                          ? 0.28 + 0.12 * pulseWave
                                          : 0.22 + 0.14 * pulseWave,
                                    ),
                                    blurRadius: widget.canSubmit
                                        ? 10 + 5 * pulseWave
                                        : 12,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          borderRadius: BorderRadius.circular(clampedRadius),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(clampedRadius),
                            onTap: widget.onPressed,
                            onTapDown: (_) {
                              if (active) setState(() => _pressed = true);
                            },
                            onTapUp: (_) {
                              if (_pressed) setState(() => _pressed = false);
                            },
                            onTapCancel: () {
                              if (_pressed) setState(() => _pressed = false);
                            },
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: disableAnim
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                                transitionBuilder: (child, anim) =>
                                    ScaleTransition(
                                      scale: anim,
                                      child: FadeTransition(
                                        opacity: anim,
                                        child: child,
                                      ),
                                    ),
                                child: widget.isGenerating
                                    ? Transform.scale(
                                        key: const ValueKey('glyph-stop'),
                                        scale: stopBreath,
                                        child: AlphaSignatureIcon.stop(
                                          size: 19,
                                          color: fgColor,
                                        ),
                                      )
                                    : Opacity(
                                        key: const ValueKey('glyph-send'),
                                        opacity: glyphOpacity,
                                        child: Transform.translate(
                                          offset: Offset(0, glyphDy),
                                          child: Transform.scale(
                                            scale: 1.0 + nudgeWave * 0.10,
                                            child: AlphaSignatureIcon.send(
                                              size: 21,
                                              color: fgColor,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SendHaloPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double progress;
  final bool active;
  final bool focusedIdle;

  const _SendHaloPainter({
    required this.color,
    required this.radius,
    required this.progress,
    required this.active,
    required this.focusedIdle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    if (active) {
      final t = Curves.easeOut.transform(progress);
      final spread = t * 9.0;
      final alpha = (1.0 - t) * 0.30;
      if (alpha <= 0.01) return;
      final rect = Rect.fromCenter(
        center: center,
        width: 42 + spread,
        height: 42 + spread,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius + spread * 0.4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = color.withValues(alpha: alpha),
      );
    } else if (focusedIdle) {
      final wave = 0.5 - 0.5 * math.cos(progress * math.pi * 2);
      final spread = wave * 4.0;
      final rect = Rect.fromCenter(
        center: center,
        width: 42 + spread,
        height: 42 + spread,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius + spread * 0.35)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = color.withValues(alpha: 0.14 + 0.10 * wave),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SendHaloPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.active != active ||
      oldDelegate.focusedIdle != focusedIdle ||
      oldDelegate.color != color ||
      oldDelegate.radius != radius;
}

class _LaunchRipplePainter extends CustomPainter {
  final Color color;
  final double radius;
  final double progress;

  const _LaunchRipplePainter({
    required this.color,
    required this.radius,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(progress);
    final alpha = (1.0 - t) * 0.48;
    if (alpha <= 0.01) return;
    final spread = t * 24.0;
    final rect = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.5),
      width: 40 + spread,
      height: 40 + spread,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius + spread * 0.45)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (2.6 * (1.0 - t)).clamp(0.8, 2.6)
        ..color = color.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _LaunchRipplePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.radius != radius;
}

class _GeneratingArcPainter extends CustomPainter {
  final Color color;
  final double progress;

  const _GeneratingArcPainter({
    required this.color,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final start = progress * math.pi * 2;
    canvas.drawArc(
      Rect.fromCenter(center: center, width: 48, height: 48),
      start,
      math.pi * 0.85,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.72),
    );
  }

  @override
  bool shouldRepaint(covariant _GeneratingArcPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
