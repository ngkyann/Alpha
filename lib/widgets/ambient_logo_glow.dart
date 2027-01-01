import 'package:flutter/material.dart';

import 'alpha_motion.dart';

/// Soft ambient radial glow echoing Alpha's logo palette (electric blue,
/// violet, cyan) behind empty lobbies on both Desktop and Mobile.
/// Smoothly morphs with a radial ripple wave when toggling between Normal Chat
/// and Temporary Chat (`24h` amber aura).
class AmbientLogoGlow extends StatefulWidget {
  final bool visible;
  final bool isTemporaryChat;
  final Alignment center;

  const AmbientLogoGlow({
    super.key,
    required this.visible,
    required this.isTemporaryChat,
    this.center = const Alignment(0, -0.10),
  });

  @override
  State<AmbientLogoGlow> createState() => _AmbientLogoGlowState();
}

class _AmbientLogoGlowState extends State<AmbientLogoGlow>
    with SingleTickerProviderStateMixin {
  static const Color _blue = Color(0xFF3B82F6);
  static const Color _violet = Color(0xFF7C3AED);
  static const Color _cyan = Color(0xFF06B6D4);
  static const Color _amber = Color(0xFFD97706);
  static const Color _amberWarm = Color(0xFFF59E0B);

  late final AnimationController _waveController;
  bool _waveIsTemp = false;

  @override
  void initState() {
    super.initState();
    _waveIsTemp = widget.isTemporaryChat;
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
  }

  @override
  void didUpdateWidget(covariant AmbientLogoGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isTemporaryChat != widget.isTemporaryChat) {
      final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      _waveIsTemp = widget.isTemporaryChat;
      if (!disableAnim) {
        _waveController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final duration = AlphaMotion.effective(
      context,
      const Duration(milliseconds: 460),
    );

    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Soft expanding wave pulse whenever switching Normal <-> Temp Chat.
            AnimatedBuilder(
              animation: _waveController,
              builder: (context, _) {
                final t = _waveController.value;
                if (!_waveController.isAnimating || t <= 0.0) {
                  return const SizedBox.shrink();
                }
                final eased = Curves.easeOutCubic.transform(t);
                final alpha = (1.0 - eased) * (isDark ? 0.28 : 0.20);
                final waveColor = _waveIsTemp ? _amberWarm : _blue;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: widget.center,
                      radius: 0.12 + eased * 1.25,
                      colors: [
                        Colors.transparent,
                        waveColor.withValues(alpha: alpha),
                        Colors.transparent,
                      ],
                      stops: const [0.52, 0.80, 1.0],
                    ),
                  ),
                );
              },
            ),
            AnimatedOpacity(
              key: const ValueKey('ambient-logo-glow'),
              duration: duration,
              curve: AlphaMotion.easeOut,
              opacity: widget.visible ? 1.0 : 0.0,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Standard Alpha logo aura (blue + violet + cyan).
                  AnimatedScale(
                    duration: duration,
                    curve: AlphaMotion.easeOut,
                    scale: widget.isTemporaryChat ? 0.90 : 1.0,
                    child: AnimatedOpacity(
                      key: const ValueKey('ambient-glow-brand'),
                      duration: duration,
                      curve: AlphaMotion.easeOut,
                      opacity: widget.isTemporaryChat ? 0.0 : 1.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: widget.center,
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
                  ),
                  // Temporary Chat amber aura.
                  AnimatedScale(
                    duration: duration,
                    curve: AlphaMotion.easeOut,
                    scale: widget.isTemporaryChat ? 1.0 : 0.90,
                    child: AnimatedOpacity(
                      key: const ValueKey('ambient-glow-temp'),
                      duration: duration,
                      curve: AlphaMotion.easeOut,
                      opacity: widget.isTemporaryChat ? 1.0 : 0.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: widget.center,
                            radius: 0.80,
                            colors: [
                              _amber.withValues(alpha: isDark ? 0.28 : 0.17),
                              _amberWarm.withValues(alpha: isDark ? 0.14 : 0.09),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.44, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
