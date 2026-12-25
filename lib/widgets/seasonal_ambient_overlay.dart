import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind, kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/app_season.dart';
import '../core/theme_manager.dart';

/// Coordinates interactive seasonal effects across the overlay and Composer
/// (e.g., melting frost on the Composer whenever the user sends a prompt).
class SeasonalEffectsController {
  SeasonalEffectsController._();
  static final SeasonalEffectsController instance =
      SeasonalEffectsController._();

  /// Incremented every time the user sends a prompt.
  final ValueNotifier<int> composerMeltRevision = ValueNotifier<int>(0);

  /// Normalized snow cap thickness resting on top of the Composer (0.0 .. 1.0).
  final ValueNotifier<double> composerFrostLevel = ValueNotifier<double>(0.9);

  /// Melts part of the snow resting on top of the Composer when sending.
  void triggerComposerMelt() {
    final next = (composerFrostLevel.value * 0.56).clamp(0.08, 1.0);
    _pendingFrost = next;
    composerFrostLevel.value = next;
    composerMeltRevision.value++;
  }

  /// Slowly re-accumulates Composer frost while winter snowfall is active,
  /// quantizing notifier updates (~0.04 step) to avoid rebuilding the frost
  /// widget on every animation frame.
  double _pendingFrost = 0.9;
  void regrowComposerFrost(double dtSeconds) {
    final current = composerFrostLevel.value;
    if (current >= 0.92) {
      _pendingFrost = current;
      return;
    }
    _pendingFrost = math.max(_pendingFrost, current);
    _pendingFrost = (_pendingFrost + dtSeconds * 0.022).clamp(0.0, 0.92);
    if ((_pendingFrost - current).abs() >= 0.04 || _pendingFrost >= 0.92) {
      composerFrostLevel.value = _pendingFrost;
    }
  }

  @visibleForTesting
  void resetForTest() {
    composerMeltRevision.value = 0;
    _pendingFrost = 0.9;
    composerFrostLevel.value = 0.9;
  }
}

/// GPU-friendly ambient weather & seasonal particle overlay:
/// - Winter: thick, slow, randomly drifting multi-depth snowfall (125 flakes),
///   an accumulating bottom snowbank spanning the entire app width, and
///   tactile pointer/touch swipe brushing snow aside with soft splash puffs.
/// - Spring / Summer / Autumn: gentle petals, glowing warm sparkles, or leaves.
///
/// Always uses `HitTestBehavior.translucent` / `IgnorePointer` so it never
/// blocks clicks, taps, text selection, or scrolling. Respects
/// `MediaQuery.disableAnimations`.
class SeasonalAmbientOverlay extends StatefulWidget {
  final Widget child;
  final DateTime? nowOverride;

  const SeasonalAmbientOverlay({
    super.key,
    required this.child,
    this.nowOverride,
  });

  @override
  State<SeasonalAmbientOverlay> createState() => _SeasonalAmbientOverlayState();
}

class _SeasonalAmbientOverlayState extends State<SeasonalAmbientOverlay>
    with SingleTickerProviderStateMixin {
  static const int _winterParticleCount = 125;
  static const int _otherParticleCount = 48;
  static const int _snowColumnCount = 64;
  static const double _maxSnowHeight = 34.0;
  static const double _snowInteractionZone = 82.0;

  late final Ticker _ticker;
  final ValueNotifier<int> _paintTick = ValueNotifier<int>(0);
  final math.Random _rng = math.Random();
  final ThemeManager _theme = ThemeManager();

  late List<_SeasonParticle> _particles;
  late List<double> _snowColumns;
  final List<_SnowPuff> _puffs = [];

  Duration? _lastElapsed;
  double _timeSeconds = 0.0;
  Offset? _lastPointerPos;
  bool _isPrimaryDragging = false;
  AppSeason? _lastSeason;

  @override
  void initState() {
    super.initState();
    _snowColumns = _seedSnowBank();
    _lastSeason = _theme.activeSeason(widget.nowOverride);
    _particles = _generateParticles(_lastSeason!);
    _ticker = createTicker(_onTick);
    _theme.seasonalEffectsEnabled.addListener(_syncPlayback);
    _theme.themeMode.addListener(_syncPlayback);
  }

  List<double> _seedSnowBank() {
    // Organic starter snowdrift so bottom snow is immediately visible.
    return List<double>.generate(_snowColumnCount, (i) {
      final t = i / (_snowColumnCount - 1);
      final waveA = math.sin(t * math.pi * 2.7 + 0.5) * 4.5;
      final waveB = math.cos(t * math.pi * 5.2 - 0.8) * 2.2;
      final edgeLift = math.pow((t - 0.5).abs() * 2.0, 2.0) * 4.0;
      return (15.0 + waveA + waveB + edgeLift).clamp(8.0, 26.0);
    });
  }

  _SeasonParticle _spawnParticle(AppSeason season, {required bool randomY}) {
    final isWinter = season == AppSeason.winter;
    // Depth tiers for winter: dust (0), mid flake (1), crisp crystal (2).
    final depthRoll = _rng.nextDouble();
    final depth = !isWinter
        ? (depthRoll < 0.45 ? 0 : 1)
        : (depthRoll < 0.48
              ? 0
              : (depthRoll < 0.84 ? 1 : 2));

    final double radius = switch (depth) {
      0 => isWinter ? (0.9 + _rng.nextDouble() * 0.9) : (1.2 + _rng.nextDouble() * 1.1),
      1 => isWinter ? (1.8 + _rng.nextDouble() * 1.4) : (2.2 + _rng.nextDouble() * 1.8),
      _ => 3.1 + _rng.nextDouble() * 2.2,
    };

    // Slow organic vertical velocity (fraction of viewport height per second).
    final double vy = switch (depth) {
      0 => 0.014 + _rng.nextDouble() * 0.014,
      1 => 0.024 + _rng.nextDouble() * 0.018,
      _ => 0.034 + _rng.nextDouble() * 0.020,
    };

    final double alpha = switch (depth) {
      0 => isWinter ? (0.24 + _rng.nextDouble() * 0.20) : (0.28 + _rng.nextDouble() * 0.22),
      1 => isWinter ? (0.48 + _rng.nextDouble() * 0.28) : (0.46 + _rng.nextDouble() * 0.30),
      _ => 0.72 + _rng.nextDouble() * 0.24,
    };

    return _SeasonParticle(
      x: _rng.nextDouble(),
      y: randomY
          ? _rng.nextDouble()
          : (season == AppSeason.summer
                ? 1.03 + _rng.nextDouble() * 0.08
                : -0.03 - _rng.nextDouble() * 0.08),
      vxBias: (_rng.nextDouble() - 0.5) * 0.008,
      vy: vy,
      swayAmp: 0.006 + _rng.nextDouble() * 0.018,
      swayFreq: 0.35 + _rng.nextDouble() * 0.9,
      phase: _rng.nextDouble() * math.pi * 2,
      radius: radius,
      alpha: alpha,
      depth: depth,
      spin: _rng.nextDouble() * math.pi * 2,
      spinSpeed: (_rng.nextDouble() - 0.5) * 0.65,
    );
  }

  List<_SeasonParticle> _generateParticles(AppSeason season) {
    final count = season == AppSeason.winter
        ? _winterParticleCount
        : _otherParticleCount;
    return List.generate(count, (_) => _spawnParticle(season, randomY: true));
  }

  void _ensureSeason(AppSeason season) {
    if (_lastSeason == season) return;
    _lastSeason = season;
    _particles = _generateParticles(season);
    _puffs.clear();
    if (season == AppSeason.winter) {
      _snowColumns = _seedSnowBank();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlayback();
  }

  void _syncPlayback() {
    if (!mounted) return;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final active = _theme.seasonalEffectsEnabled.value && !disableAnim;
    if (active) {
      _ensureSeason(_theme.activeSeason(widget.nowOverride));
      if (!_ticker.isActive) {
        _lastElapsed = null;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) {
        _ticker.stop();
        _lastElapsed = null;
      }
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || !_theme.seasonalEffectsEnabled.value) return;
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    final dt = prev == null
        ? 0.016
        : ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _timeSeconds += dt;

    final season = _theme.activeSeason(widget.nowOverride);
    _ensureSeason(season);

    if (season == AppSeason.winter) {
      SeasonalEffectsController.instance.regrowComposerFrost(dt);
    }

    for (var i = 0; i < _particles.length; i++) {
      final p = _particles[i];
      p.spin += p.spinSpeed * dt;
      final swayVel =
          math.cos(_timeSeconds * p.swayFreq + p.phase) * p.swayAmp +
          math.sin(_timeSeconds * p.swayFreq * 0.47 + p.phase * 1.7) *
              (p.swayAmp * 0.5);

      p.x += (p.vxBias + swayVel) * dt;
      if (p.x < -0.04) p.x += 1.08;
      if (p.x > 1.04) p.x -= 1.08;

      if (season == AppSeason.summer) {
        p.y -= p.vy * dt;
        if (p.y < -0.05) {
          _particles[i] = _spawnParticle(season, randomY: false);
        }
      } else {
        p.y += p.vy * dt;
        if (p.y > 1.02) {
          if (season == AppSeason.winter) {
            final col = (p.x.clamp(0.0, 0.9999) * _snowColumnCount).floor();
            final deposit = p.depth == 2 ? 0.42 : (p.depth == 1 ? 0.24 : 0.12);
            _snowColumns[col] = (_snowColumns[col] + deposit).clamp(
              0.0,
              _maxSnowHeight,
            );
          }
          _particles[i] = _spawnParticle(season, randomY: false);
        }
      }
    }

    // Smooth snowbank slightly every frame so drifts look fluffy and organic.
    if (season == AppSeason.winter) {
      for (var i = 1; i < _snowColumnCount - 1; i++) {
        final avg = (_snowColumns[i - 1] + _snowColumns[i + 1]) * 0.5;
        final diff = avg - _snowColumns[i];
        if (diff.abs() > 2.2) {
          _snowColumns[i] += diff * (dt * 1.4).clamp(0.0, 0.18);
        }
      }
      // Subtle splash puff physics.
      for (var i = _puffs.length - 1; i >= 0; i--) {
        final puff = _puffs[i];
        puff.life -= dt * 1.8;
        if (puff.life <= 0) {
          _puffs.removeAt(i);
          continue;
        }
        puff.x += puff.vx * dt;
        puff.y += puff.vy * dt;
        puff.vy += 120.0 * dt;
      }
    }

    _paintTick.value++;
  }

  bool _isDragAllowed(PointerEvent event) {
    if (event.kind == PointerDeviceKind.touch) return true;
    return (event.buttons & kPrimaryButton) != 0;
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!_theme.seasonalEffectsEnabled.value) return;
    if (_theme.activeSeason(widget.nowOverride) != AppSeason.winter) return;
    if (!_isDragAllowed(event)) {
      _isPrimaryDragging = false;
      _lastPointerPos = null;
      return;
    }
    _isPrimaryDragging = true;
    _lastPointerPos = event.localPosition;
  }

  void _handlePointerEnd(PointerEvent _) {
    _isPrimaryDragging = false;
    _lastPointerPos = null;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_theme.seasonalEffectsEnabled.value) return;
    if (_theme.activeSeason(widget.nowOverride) != AppSeason.winter) return;
    if (!_isPrimaryDragging || !_isDragAllowed(event)) {
      _isPrimaryDragging = false;
      _lastPointerPos = null;
      return;
    }

    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final size = box.size;
    if (size.width <= 0 || size.height <= 0) return;

    final pos = event.localPosition;
    final prev = _lastPointerPos;
    _lastPointerPos = pos;
    if (prev == null) return;

    final dx = pos.dx - prev.dx;
    final dy = pos.dy - prev.dy;
    final speed = math.sqrt(dx * dx + dy * dy);
    if (speed < 1.5) return;

    final nx = (pos.dx / size.width).clamp(0.0, 1.0);
    final distFromBottom = size.height - pos.dy;

    // Sweep accumulated bottom snowbank only when left-click dragging (or touch dragging).
    // Falling snowflakes are intentionally unaffected by pointer movement.
    if (distFromBottom >= -12 && distFromBottom <= _snowInteractionZone) {
      final centerCol = (nx * (_snowColumnCount - 1)).round();
      final strength = (speed / 12.0).clamp(0.9, 6.5);
      var displaced = 0.0;

      for (var offset = -4; offset <= 4; offset++) {
        final col = centerCol + offset;
        if (col < 0 || col >= _snowColumnCount) continue;
        final falloff = math.exp(-(offset * offset) / 4.2);
        final carve = math.min(_snowColumns[col], strength * falloff);
        _snowColumns[col] = (_snowColumns[col] - carve).clamp(
          0.0,
          _maxSnowHeight,
        );
        displaced += carve;
      }

      // Gently bank part of the swept snow onto the left/right edges.
      final sideShare = displaced * 0.22;
      final leftFlank = (centerCol - 5).clamp(0, _snowColumnCount - 1);
      final rightFlank = (centerCol + 5).clamp(0, _snowColumnCount - 1);
      _snowColumns[leftFlank] = (_snowColumns[leftFlank] + sideShare).clamp(
        0.0,
        _maxSnowHeight,
      );
      _snowColumns[rightFlank] = (_snowColumns[rightFlank] + sideShare).clamp(
        0.0,
        _maxSnowHeight,
      );

      // Spawn a few soft drifting snow splash puffs.
      if (displaced > 0.3 && _puffs.length < 48) {
        final count = (displaced * 0.6).round().clamp(1, 3);
        for (var k = 0; k < count; k++) {
          _puffs.add(
            _SnowPuff(
              x: pos.dx + (_rng.nextDouble() - 0.5) * 24.0,
              y: size.height - (_snowColumns[centerCol].clamp(4.0, 24.0)),
              vx: dx * 1.4 + (_rng.nextDouble() - 0.5) * 65.0,
              vy: -35.0 - _rng.nextDouble() * 55.0,
              radius: 1.4 + _rng.nextDouble() * 2.2,
              life: 0.7 + _rng.nextDouble() * 0.45,
            ),
          );
        }
      }
      _paintTick.value++;
    }
  }

  @override
  void dispose() {
    _theme.seasonalEffectsEnabled.removeListener(_syncPlayback);
    _theme.themeMode.removeListener(_syncPlayback);
    _ticker.dispose();
    _paintTick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ValueListenableBuilder<bool>(
      valueListenable: _theme.seasonalEffectsEnabled,
      builder: (context, enabled, child) {
        if (!enabled || disableAnim) return child!;
        final season = _theme.activeSeason(widget.nowOverride);
        if (_lastSeason != season) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _ensureSeason(season));
            }
          });
        }
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _handlePointerDown,
          onPointerMove: _handlePointerMove,
          onPointerUp: _handlePointerEnd,
          onPointerCancel: _handlePointerEnd,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              child!,
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      key: ValueKey('seasonal-particles-${season.name}'),
                      painter: SeasonParticlePainter._(
                        season: season,
                        snowColumns: _snowColumns,
                        _particles,
                        _puffs,
                        repaint: _paintTick,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _SeasonParticle {
  double x;
  double y;
  final double vxBias;
  final double vy;
  final double swayAmp;
  final double swayFreq;
  final double phase;
  final double radius;
  final double alpha;
  final int depth;
  double spin;
  final double spinSpeed;

  _SeasonParticle({
    required this.x,
    required this.y,
    required this.vxBias,
    required this.vy,
    required this.swayAmp,
    required this.swayFreq,
    required this.phase,
    required this.radius,
    required this.alpha,
    required this.depth,
    required this.spin,
    required this.spinSpeed,
  });
}

class _SnowPuff {
  double x;
  double y;
  double vx;
  double vy;
  final double radius;
  double life;

  _SnowPuff({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.life,
  });
}

/// Exposed painter for tests verifying particle density and bottom snowbank state.
class SeasonParticlePainter extends CustomPainter {
  final AppSeason season;
  final List<double> snowColumns;
  final List<_SeasonParticle> _particles;
  final List<_SnowPuff> _puffs;
  Size? _cachedBankSize;
  Shader? _cachedBankShader;

  SeasonParticlePainter._(
    this._particles,
    this._puffs, {
    required this.season,
    required this.snowColumns,
    super.repaint,
  });

  int get particleCount => _particles.length;
  int get snowColumnCount => snowColumns.length;

  @override
  void paint(Canvas canvas, Size size) {
    final baseColor = switch (season) {
      AppSeason.winter => const Color(0xFFEAF4FF),
      AppSeason.spring => const Color(0xFFF9A8D4),
      AppSeason.summer => const Color(0xFFFDE68A),
      AppSeason.autumn => const Color(0xFFF59E56),
    };
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final crystalPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final p in _particles) {
      final cx = p.x * size.width;
      final cy = p.y * size.height;
      if (cx < -10 || cx > size.width + 10 || cy < -10 || cy > size.height + 10) {
        continue;
      }

      if (season == AppSeason.winter && p.depth == 2) {
        // Foreground delicate 6-point crystal star flake.
        crystalPaint
          ..color = Colors.white.withValues(alpha: p.alpha)
          ..strokeWidth = 1.05;
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(p.spin);
        for (var arm = 0; arm < 6; arm++) {
          canvas.rotate(math.pi / 3.0);
          canvas.drawLine(
            Offset.zero,
            Offset(0, -p.radius),
            crystalPaint,
          );
          final b = p.radius * 0.52;
          canvas.drawLine(
            Offset(0, -b),
            Offset(-b * 0.35, -b - p.radius * 0.24),
            crystalPaint,
          );
          canvas.drawLine(
            Offset(0, -b),
            Offset(b * 0.35, -b - p.radius * 0.24),
            crystalPaint,
          );
        }
        canvas.restore();
      } else if (season == AppSeason.spring || season == AppSeason.autumn) {
        fillPaint.color = baseColor.withValues(alpha: p.alpha);
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(p.spin);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.radius * 2.6,
            height: p.radius * 1.4,
          ),
          fillPaint,
        );
        canvas.restore();
      } else {
        fillPaint.color = baseColor.withValues(alpha: p.alpha);
        canvas.drawCircle(Offset(cx, cy), p.radius, fillPaint);
      }
    }

    if (season == AppSeason.winter && snowColumns.length >= 2) {
      _paintBottomSnowbank(canvas, size);
      for (final puff in _puffs) {
        fillPaint.color = Colors.white.withValues(
          alpha: (puff.life * 0.72).clamp(0.0, 0.75),
        );
        canvas.drawCircle(Offset(puff.x, puff.y), puff.radius, fillPaint);
      }
    }
  }

  void _paintBottomSnowbank(Canvas canvas, Size size) {
    final step = size.width / (snowColumns.length - 1);
    final bankPath = Path()..moveTo(0, size.height);
    final rimPath = Path();

    final firstY = size.height - snowColumns.first;
    bankPath.lineTo(0, firstY);
    rimPath.moveTo(0, firstY);

    for (var i = 0; i < snowColumns.length - 1; i++) {
      final x0 = i * step;
      final y0 = size.height - snowColumns[i];
      final x1 = (i + 1) * step;
      final y1 = size.height - snowColumns[i + 1];
      final midX = (x0 + x1) * 0.5;
      final midY = (y0 + y1) * 0.5;
      bankPath.quadraticBezierTo(x0, y0, midX, midY);
      rimPath.quadraticBezierTo(x0, y0, midX, midY);
    }

    final lastY = size.height - snowColumns.last;
    bankPath
      ..lineTo(size.width, lastY)
      ..lineTo(size.width, size.height)
      ..close();
    rimPath.lineTo(size.width, lastY);

    if (_cachedBankSize != size || _cachedBankShader == null) {
      _cachedBankSize = size;
      final bankRect = Rect.fromLTWH(0, size.height - 38, size.width, 38);
      _cachedBankShader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xEFFFFFFF),
          Color(0xDCEAF4FF),
          Color(0xC9BEDAF5),
        ],
      ).createShader(bankRect);
    }
    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = _cachedBankShader;

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Colors.white.withValues(alpha: 0.9);

    canvas.drawPath(bankPath, fillPaint);
    canvas.drawPath(rimPath, rimPaint);
  }

  @override
  bool shouldRepaint(covariant SeasonParticlePainter oldDelegate) =>
      oldDelegate.season != season;
}

/// Fluffy snow cap painted along the top edge of the Composer during winter.
class ComposerFrostPainter extends CustomPainter {
  final double frostLevel;

  const ComposerFrostPainter({required this.frostLevel});

  @override
  void paint(Canvas canvas, Size size) {
    if (frostLevel <= 0.02 || size.width <= 0 || size.height <= 0) return;
    final h = size.height;
    final w = size.width;
    final path = Path()..moveTo(0, h);
    final points = <(double, double)>[
      (0.0, h * 0.98),
      (0.08, h * (1.0 - 0.52 * frostLevel)),
      (0.18, h * (1.0 - 0.92 * frostLevel)),
      (0.28, h * (1.0 - 0.64 * frostLevel)),
      (0.41, h * (1.0 - 1.0 * frostLevel)),
      (0.55, h * (1.0 - 0.58 * frostLevel)),
      (0.68, h * (1.0 - 0.88 * frostLevel)),
      (0.81, h * (1.0 - 0.62 * frostLevel)),
      (0.92, h * (1.0 - 0.78 * frostLevel)),
      (1.0, h * 0.98),
    ];

    for (var i = 0; i < points.length - 1; i++) {
      final p0 = Offset(points[i].$1 * w, points[i].$2);
      final p1 = Offset(points[i + 1].$1 * w, points[i + 1].$2);
      final mid = Offset((p0.dx + p1.dx) * 0.5, (p0.dy + p1.dy) * 0.5);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path
      ..lineTo(w, h)
      ..close();

    final rect = Rect.fromLTWH(0, 0, w, h);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: (0.94 * frostLevel).clamp(0.12, 0.96)),
            const Color(0xFFDCEEFF).withValues(
              alpha: (0.82 * frostLevel).clamp(0.08, 0.85),
            ),
            const Color(0xFFBBD9F5).withValues(
              alpha: (0.45 * frostLevel).clamp(0.0, 0.5),
            ),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant ComposerFrostPainter oldDelegate) =>
      oldDelegate.frostLevel != frostLevel;
}
