import 'package:flutter/material.dart';

import 'alpha_motion.dart';

/// Soft ambient radial glow echoing Alpha's logo palette (electric blue,
/// violet, cyan) behind empty lobbies on both Desktop and Mobile.
/// Smoothly cross-fades to warm amber when Temporary Chat mode is active.
class AmbientLogoGlow extends StatelessWidget {
  final bool visible;
  final bool isTemporaryChat;
  final Alignment center;

  const AmbientLogoGlow({
    super.key,
    required this.visible,
    required this.isTemporaryChat,
    this.center = const Alignment(0, -0.10),
  });

  static const Color _blue = Color(0xFF3B82F6);
  static const Color _violet = Color(0xFF7C3AED);
  static const Color _cyan = Color(0xFF06B6D4);
  static const Color _amber = Color(0xFFD97706);
  static const Color _amberWarm = Color(0xFFF59E0B);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final duration = AlphaMotion.effective(context, AlphaMotion.slow);

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedOpacity(
          key: const ValueKey('ambient-logo-glow'),
          duration: duration,
          curve: AlphaMotion.easeOut,
          opacity: visible ? 1.0 : 0.0,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Standard Alpha logo aura (blue + violet + cyan).
              AnimatedOpacity(
                key: const ValueKey('ambient-glow-brand'),
                duration: duration,
                curve: AlphaMotion.easeOut,
                opacity: isTemporaryChat ? 0.0 : 1.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: center,
                      radius: 0.78,
                      colors: [
                        _blue.withValues(alpha: isDark ? 0.22 : 0.14),
                        _violet.withValues(alpha: isDark ? 0.14 : 0.085),
                        _cyan.withValues(alpha: isDark ? 0.06 : 0.04),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.36, 0.68, 1.0],
                    ),
                  ),
                ),
              ),
              // Temporary Chat amber aura.
              AnimatedOpacity(
                key: const ValueKey('ambient-glow-temp'),
                duration: duration,
                curve: AlphaMotion.easeOut,
                opacity: isTemporaryChat ? 1.0 : 0.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: center,
                      radius: 0.78,
                      colors: [
                        _amber.withValues(alpha: isDark ? 0.24 : 0.15),
                        _amberWarm.withValues(alpha: isDark ? 0.12 : 0.08),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.44, 1.0],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
