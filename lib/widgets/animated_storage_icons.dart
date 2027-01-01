import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'alpha_icons.dart';

/// Storage drive icon that animates softly while the Storage section is open
/// (gentle breathing pulse + blinking read/write activity LED).
class AnimatedStorageGlyph extends StatefulWidget {
  final bool active;
  final double size;
  final Color? color;

  const AnimatedStorageGlyph({
    super.key,
    required this.active,
    this.size = 19,
    this.color,
  });

  @override
  State<AnimatedStorageGlyph> createState() => _AnimatedStorageGlyphState();
}

class _AnimatedStorageGlyphState extends State<AnimatedStorageGlyph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(covariant AnimatedStorageGlyph oldWidget) {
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
      return AlphaIcon(AlphaIcons.storage, size: widget.size, color: iconColor);
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final wave = 0.5 - 0.5 * math.cos(_controller.value * math.pi * 2);
          final scale = 1.0 + wave * 0.07;
          final ledAlpha = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(_controller.value * math.pi * 4));
          return SizedBox(
            width: widget.size + 4,
            height: widget.size + 4,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.scale(
                  scale: scale,
                  child: AlphaIcon(
                    AlphaIcons.storage,
                    size: widget.size,
                    color: iconColor,
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    width: 5.5,
                    height: 5.5,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: ledAlpha),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: iconColor.withValues(alpha: ledAlpha * 0.6),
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

enum StorageTabKind { images, files, chats }

/// Sub-tab icon for Storage (`Images` / `Files` / `Chats`) that plays its own
/// distinct micro-animation only while that tab is actively selected.
class AnimatedStorageTabIcon extends StatefulWidget {
  final StorageTabKind kind;
  final bool active;
  final double size;

  const AnimatedStorageTabIcon({
    super.key,
    required this.kind,
    required this.active,
    this.size = 18,
  });

  @override
  State<AnimatedStorageTabIcon> createState() => _AnimatedStorageTabIconState();
}

class _AnimatedStorageTabIconState extends State<AnimatedStorageTabIcon>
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
  void didUpdateWidget(covariant AnimatedStorageTabIcon oldWidget) {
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
      StorageTabKind.images => AlphaIcons.image,
      StorageTabKind.files => AlphaIcons.file,
      StorageTabKind.chats => AlphaIcons.chatBubble,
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
            // Images: gentle zoom-breathe + subtle tilt.
            StorageTabKind.images => Transform.rotate(
              angle: math.sin(t * math.pi * 2) * 0.075,
              child: Transform.scale(scale: 1.0 + wave * 0.13, child: child),
            ),
            // Files: soft floating lift like opening a folder/sheet.
            StorageTabKind.files => Transform.translate(
              offset: Offset(0, -wave * 2.6),
              child: Transform.scale(scale: 1.0 + wave * 0.06, child: child),
            ),
            // Chats: rhythmic double-beat talk bubble pop.
            StorageTabKind.chats => Transform.scale(
              scale: 1.0 + math.pow(math.sin(t * math.pi * 2).abs(), 2) * 0.14,
              child: child,
            ),
          };
        },
        child: icon,
      ),
    );
  }
}
