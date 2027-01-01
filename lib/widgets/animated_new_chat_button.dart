import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme_manager.dart';
import 'alpha_signature_icons.dart';

/// Tactile, theme-aware animated **New Chat** button used across Alpha's
/// sidebar (`expanded: true`), collapsed rail, and chat topbar.
///
/// - Follows the active theme's corner geometry (`ThemeVisualStyle`).
/// - **Hover:** soft accent glow, subtle lift, and gentle sheen sweep (expanded).
/// - **Tap:** crisp squish + expanding accent ripple ring + playful glyph pop.
/// - Respects `MediaQuery.disableAnimations`.
class AnimatedNewChatButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final String? label;
  final String? tooltip;
  final bool expanded;

  const AnimatedNewChatButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.tooltip,
  }) : expanded = true;

  const AnimatedNewChatButton.icon({
    super.key,
    required this.onPressed,
    required this.tooltip,
  }) : expanded = false,
       label = null;

  @override
  State<AnimatedNewChatButton> createState() => _AnimatedNewChatButtonState();
}

class _AnimatedNewChatButtonState extends State<AnimatedNewChatButton>
    with TickerProviderStateMixin {
  late final AnimationController _tapController;
  late final AnimationController _sheenController;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _tapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _sheenController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
  }

  @override
  void dispose() {
    _tapController.dispose();
    _sheenController.dispose();
    super.dispose();
  }

  void _handleHover(bool inside) {
    if (_hovered == inside) return;
    setState(() => _hovered = inside);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (inside && !disableAnim && widget.expanded && widget.onPressed != null) {
      _sheenController.forward(from: 0.0);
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
    final enabled = widget.onPressed != null;

    final scale = !enabled
        ? 1.0
        : _pressed
        ? (widget.expanded ? 0.965 : 0.90)
        : (_hovered ? (widget.expanded ? 1.016 : 1.08) : 1.0);

    final radius = widget.expanded
        ? visual.buttonRadius.clamp(4.0, 22.0)
        : visual.iconBtnRadius.clamp(4.0, 14.0);

    Widget content = AnimatedBuilder(
      animation: Listenable.merge([_tapController, _sheenController]),
      builder: (context, _) {
        final tapT = _tapController.value;
        final isBursting = _tapController.isAnimating && tapT > 0;
        final iconWave = isBursting ? math.sin(tapT * math.pi) : 0.0;
        final iconScale = 1.0 + iconWave * 0.24 + (_hovered && enabled ? 0.08 : 0.0);
        final iconTilt = isBursting
            ? math.sin(tapT * math.pi * 2) * 0.22
            : (_hovered && enabled ? -0.10 : 0.0);

        if (widget.expanded) {
          final sheenT = _sheenController.value;
          final showSheen = _sheenController.isAnimating && sheenT > 0 && sheenT < 1;
          final bgTint = enabled
              ? Color.alphaBlend(
                  colors.primary.withValues(alpha: _hovered ? 0.16 : 0.10),
                  colors.surface,
                )
              : colors.surfaceContainerHighest.withValues(alpha: 0.65);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (isBursting && !disableAnim)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _TapRippleRingPainter(
                        color: colors.primary,
                        radius: radius,
                        progress: tapT,
                      ),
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
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  height: 44,
                  decoration: BoxDecoration(
                    color: bgTint,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: enabled
                          ? colors.primary.withValues(
                              alpha: _hovered ? 0.72 : 0.34,
                            )
                          : colors.outlineVariant,
                      width: visual.borderWidth,
                    ),
                    boxShadow: enabled && _hovered
                        ? [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.18),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (showSheen)
                          IgnorePointer(
                            child: CustomPaint(
                              painter: _SheenSweepPainter(
                                progress: sheenT,
                                color: colors.primary,
                              ),
                            ),
                          ),
                        Material(
                          type: MaterialType.transparency,
                          child: InkWell(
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
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: enabled
                                          ? colors.primary
                                          : colors.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(
                                        (radius * 0.65).clamp(3.0, 14.0),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Transform.rotate(
                                      angle: iconTilt,
                                      child: Transform.scale(
                                        scale: iconScale,
                                        child: AlphaSignatureIcon.newChat(
                                          size: 16,
                                          color: enabled
                                              ? colors.onPrimary
                                              : colors.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      widget.label ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                            color: enabled
                                                ? (_hovered
                                                      ? colors.primary
                                                      : colors.onSurface)
                                                : colors.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        // Compact icon variant (topbar & collapsed rail).
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (isBursting && !disableAnim)
              IgnorePointer(
                child: CustomPaint(
                  size: const Size(38, 38),
                  painter: _TapRippleRingPainter(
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
                    : const Duration(milliseconds: 180),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: enabled
                      ? colors.primary.withValues(
                          alpha: _hovered ? 0.18 : 0.10,
                        )
                      : colors.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(
                    color: enabled
                        ? colors.primary.withValues(
                            alpha: _hovered ? 0.55 : 0.28,
                          )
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
                        angle: iconTilt,
                        child: Transform.scale(
                          scale: iconScale,
                          child: AlphaSignatureIcon.newChat(
                            size: 19,
                            color: enabled
                                ? colors.primary
                                : colors.onSurfaceVariant.withValues(
                                    alpha: 0.5,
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
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      content = Tooltip(message: widget.tooltip!, child: content);
    }

    return MouseRegion(
      onEnter: (_) => _handleHover(true),
      onExit: (_) {
        _handleHover(false);
        if (_pressed) setState(() => _pressed = false);
      },
      child: RepaintBoundary(child: content),
    );
  }
}

class _TapRippleRingPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double progress;

  const _TapRippleRingPainter({
    required this.color,
    required this.radius,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(progress);
    final alpha = (1.0 - t) * 0.42;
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
        ..strokeWidth = (2.0 * (1.0 - t)).clamp(0.7, 2.0)
        ..color = color.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _TapRippleRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.radius != radius;
}

class _SheenSweepPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _SheenSweepPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bandW = size.width * 0.34;
    final x = -bandW + (size.width + bandW * 2) * Curves.easeOut.transform(progress);
    final rect = Rect.fromLTWH(x, -size.height * 0.2, bandW, size.height * 1.4);
    canvas.save();
    canvas.transform(Matrix4.skewX(-0.32).storage);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: 0.0),
            color.withValues(alpha: 0.20),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SheenSweepPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
