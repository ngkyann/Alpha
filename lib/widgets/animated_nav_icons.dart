import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme_manager.dart';
import 'alpha_icons.dart';

/// Module icon that subtly animates while the Module workspace is open
/// (gentle modular wobble + pulsing accent status dot).
class AnimatedModuleGlyph extends StatefulWidget {
  final bool active;
  final double size;
  final Color? color;

  const AnimatedModuleGlyph({
    super.key,
    required this.active,
    this.size = 19,
    this.color,
  });

  @override
  State<AnimatedModuleGlyph> createState() => _AnimatedModuleGlyphState();
}

class _AnimatedModuleGlyphState extends State<AnimatedModuleGlyph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(covariant AnimatedModuleGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _syncLoop();
    }
  }

  void _syncLoop() {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.active && !disableAnim) {
      if (!_controller.isAnimating) _controller.repeat();
    } else if (_controller.isAnimating) {
      _controller
        ..stop()
        ..value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final iconColor = widget.color ??
        (widget.active ? colors.primary : colors.onSurfaceVariant);

    if (!widget.active) {
      return AlphaIcon(AlphaIcons.plugin, size: widget.size, color: iconColor);
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final wave = 0.5 - 0.5 * math.cos(t * math.pi * 2);
          final wobble = math.sin(t * math.pi * 2) * 0.075;
          final dotAlpha = 0.4 + 0.6 * wave;
          return SizedBox(
            width: widget.size + 4,
            height: widget.size + 4,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.rotate(
                  angle: wobble,
                  child: Transform.scale(
                    scale: 1.0 + wave * 0.07,
                    child: AlphaIcon(
                      AlphaIcons.plugin,
                      size: widget.size,
                      color: iconColor,
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    width: 5.5,
                    height: 5.5,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: dotAlpha),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: iconColor.withValues(alpha: dotAlpha * 0.55),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

enum ModuleTabKind { skills, plugins, link }

/// Sub-tab icon for Module (`Skills` / `Plugins` / `Link`) that plays its own
/// distinct micro-animation only while that tab is actively selected.
class AnimatedModuleTabIcon extends StatefulWidget {
  final ModuleTabKind kind;
  final bool active;
  final double size;

  const AnimatedModuleTabIcon({
    super.key,
    required this.kind,
    required this.active,
    this.size = 17,
  });

  @override
  State<AnimatedModuleTabIcon> createState() => _AnimatedModuleTabIconState();
}

class _AnimatedModuleTabIconState extends State<AnimatedModuleTabIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(covariant AnimatedModuleTabIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _syncLoop();
    }
  }

  void _syncLoop() {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.active && !disableAnim) {
      if (!_controller.isAnimating) _controller.repeat();
    } else if (_controller.isAnimating) {
      _controller
        ..stop()
        ..value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glyph = switch (widget.kind) {
      ModuleTabKind.skills => AlphaIcons.sparkles,
      ModuleTabKind.plugins => AlphaIcons.plugin,
      ModuleTabKind.link => AlphaIcons.link,
    };
    final icon = AlphaIcon(glyph, size: widget.size);
    if (!widget.active) return icon;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          final wave = 0.5 - 0.5 * math.cos(t * math.pi * 2);
          return switch (widget.kind) {
            // Skills: gentle twinkling sparkle breathe + sway.
            ModuleTabKind.skills => Transform.rotate(
              angle: math.sin(t * math.pi * 2) * 0.14,
              child: Transform.scale(scale: 1.0 + wave * 0.16, child: child),
            ),
            // Plugins: subtle snap-in modular pulse.
            ModuleTabKind.plugins => Transform.rotate(
              angle: math.sin(t * math.pi * 2) * 0.08,
              child: Transform.scale(scale: 1.0 + wave * 0.10, child: child),
            ),
            // Link: gentle diagonal pull as if connecting two nodes.
            ModuleTabKind.link => Transform.translate(
              offset: Offset(
                math.sin(t * math.pi * 2) * 1.4,
                -math.sin(t * math.pi * 2) * 1.0,
              ),
              child: Transform.scale(scale: 1.0 + wave * 0.08, child: child),
            ),
          };
        },
        child: icon,
      ),
    );
  }
}

/// Interactive animated search icon button for the sidebar header and rail.
/// Features a subtle tinted pill on hover, playful magnifying-glass scan tilt,
/// press squish, and expanding tap ripple ring.
class AnimatedSearchButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final String tooltip;
  final double size;

  const AnimatedSearchButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    this.size = 18,
  });

  @override
  State<AnimatedSearchButton> createState() => _AnimatedSearchButtonState();
}

class _AnimatedSearchButtonState extends State<AnimatedSearchButton>
    with TickerProviderStateMixin {
  late final AnimationController _scanController;
  late final AnimationController _tapController;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _tapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void dispose() {
    _scanController.dispose();
    _tapController.dispose();
    super.dispose();
  }

  void _setHover(bool inside) {
    if (_hovered == inside) return;
    setState(() => _hovered = inside);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (inside && !disableAnim && widget.onPressed != null) {
      _scanController.forward(from: 0.0);
    }
  }

  void _handleTap() {
    final cb = widget.onPressed;
    if (cb == null) return;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!disableAnim) {
      _tapController.forward(from: 0.0);
    }
    cb();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final visual = ThemeVisualStyle.forMode(ThemeManager().effectiveThemeMode);
    final radius = visual.iconBtnRadius.clamp(4.0, 12.0);
    final enabled = widget.onPressed != null;

    final scale = !enabled
        ? 1.0
        : _pressed
        ? 0.88
        : (_hovered ? 1.08 : 1.0);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => _setHover(true),
        onExit: (_) {
          _setHover(false);
          if (_pressed) setState(() => _pressed = false);
        },
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_scanController, _tapController]),
            builder: (context, _) {
              final scanT = _scanController.value;
              final scanAngle = _scanController.isAnimating
                  ? math.sin(scanT * math.pi * 2) * 0.20
                  : 0.0;
              final tapT = _tapController.value;
              final bursting = _tapController.isAnimating && tapT > 0;
              final iconPop = bursting ? (1.0 + math.sin(tapT * math.pi) * 0.22) : 1.0;

              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (bursting && !disableAnim)
                    IgnorePointer(
                      child: CustomPaint(
                        size: const Size(34, 34),
                        painter: _SearchRipplePainter(
                          color: colors.primary,
                          radius: radius,
                          progress: tapT,
                        ),
                      ),
                    ),
                  AnimatedScale(
                    scale: scale,
                    duration: disableAnim
                        ? Duration.zero
                        : const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    child: AnimatedContainer(
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _hovered && enabled
                            ? colors.primary.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(radius),
                        border: Border.all(
                          color: _hovered && enabled
                              ? colors.primary.withValues(alpha: 0.42)
                              : Colors.transparent,
                          width: 1.0,
                        ),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        borderRadius: BorderRadius.circular(radius),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(radius),
                          onTap: enabled ? _handleTap : null,
                          onTapDown: (_) {
                            if (enabled) setState(() => _pressed = true);
                          },
                          onTapUp: (_) {
                            if (_pressed) setState(() => _pressed = false);
                          },
                          onTapCancel: () {
                            if (_pressed) setState(() => _pressed = false);
                          },
                          child: Center(
                            child: Transform.rotate(
                              angle: scanAngle,
                              child: Transform.scale(
                                scale: iconPop,
                                child: AlphaIcon(
                                  AlphaIcons.search,
                                  size: widget.size,
                                  color: _hovered && enabled
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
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
    );
  }
}

class _SearchRipplePainter extends CustomPainter {
  final Color color;
  final double radius;
  final double progress;

  const _SearchRipplePainter({
    required this.color,
    required this.radius,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(progress);
    final alpha = (1.0 - t) * 0.40;
    if (alpha <= 0.01) return;
    final spread = t * 14.0;
    final rect = Rect.fromLTWH(
      -spread * 0.5,
      -spread * 0.5,
      size.width + spread,
      size.height + spread,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius + spread * 0.35)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (1.8 * (1.0 - t)).clamp(0.7, 1.8)
        ..color = color.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _SearchRipplePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.radius != radius;
}

/// Settings gear/dial icon that rotates playfully on hover (`+60°`), performs
/// a crisp full `360°` spring spin on every click ([spinTrigger]), and shows a
/// subtle active accent dot while the Settings section is open.
class AnimatedSettingsGlyph extends StatefulWidget {
  final bool active;
  final bool hovered;
  final int spinTrigger;
  final double size;
  final Color? color;

  const AnimatedSettingsGlyph({
    super.key,
    required this.active,
    this.hovered = false,
    this.spinTrigger = 0,
    this.size = 19,
    this.color,
  });

  @override
  State<AnimatedSettingsGlyph> createState() => _AnimatedSettingsGlyphState();
}

class _AnimatedSettingsGlyphState extends State<AnimatedSettingsGlyph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedSettingsGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!disableAnim && widget.spinTrigger != oldWidget.spinTrigger) {
      _spinController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final iconColor = widget.color ??
        ((widget.active || widget.hovered)
            ? colors.primary
            : colors.onSurfaceVariant);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _spinController,
        builder: (context, _) {
          final spinT = _spinController.value;
          final spinning = _spinController.isAnimating && spinT > 0;
          final spinAngle = spinning
              ? Curves.easeOutBack.transform(spinT) * math.pi * 2
              : 0.0;
          final popScale = spinning
              ? (1.0 + math.sin(spinT * math.pi) * 0.18)
              : 1.0;

          return SizedBox(
            width: widget.size + 4,
            height: widget.size + 4,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedRotation(
                  turns: widget.hovered ? (1 / 6) : 0.0,
                  duration: disableAnim
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: Transform.rotate(
                    angle: spinAngle,
                    child: Transform.scale(
                      scale: popScale,
                      child: AlphaIcon(
                        AlphaIcons.settings,
                        size: widget.size,
                        color: iconColor,
                      ),
                    ),
                  ),
                ),
                if (widget.active)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 5.5,
                      height: 5.5,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: 0.55),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Reusable refresh/regenerate button that twists slightly on hover, spins
/// smoothly `360°` on every press, and loops continuously while [spinning] is true.
class AnimatedRefreshButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final String tooltip;
  final bool spinning;
  final double size;
  final VisualDensity? visualDensity;

  const AnimatedRefreshButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    this.spinning = false,
    this.size = 20,
    this.visualDensity,
  });

  @override
  State<AnimatedRefreshButton> createState() => _AnimatedRefreshButtonState();
}

class _AnimatedRefreshButtonState extends State<AnimatedRefreshButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant AnimatedRefreshButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spinning != oldWidget.spinning) {
      _syncSpin();
    }
  }

  void _syncSpin() {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnim) {
      _controller
        ..stop()
        ..value = 0.0;
      return;
    }
    if (widget.spinning) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.animateTo(
        1.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _handlePress() {
    final cb = widget.onPressed;
    if (cb == null) return;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!disableAnim && !widget.spinning) {
      _controller.forward(from: 0.0);
    }
    cb();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final enabled = widget.onPressed != null;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: IconButton(
        tooltip: widget.tooltip,
        visualDensity: widget.visualDensity,
        onPressed: enabled ? _handlePress : null,
        icon: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final active = _controller.isAnimating && t > 0;
            final spinAngle = widget.spinning
                ? t * math.pi * 2
                : (active ? Curves.easeOutCubic.transform(t) * math.pi * 2 : 0.0);
            final pop = active && !widget.spinning
                ? (1.0 + math.sin(t * math.pi) * 0.14)
                : 1.0;

            return AnimatedRotation(
              turns: (_hovered && enabled && !widget.spinning) ? 0.10 : 0.0,
              duration: disableAnim
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: Transform.rotate(
                angle: spinAngle,
                child: Transform.scale(
                  scale: pop,
                  child: AlphaIcon(
                    AlphaIcons.refresh,
                    size: widget.size,
                    color: (widget.spinning || (_hovered && enabled))
                        ? colors.primary
                        : null,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
