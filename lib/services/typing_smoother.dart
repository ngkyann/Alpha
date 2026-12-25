import 'package:flutter/widgets.dart';

/// Unified typing speed presets matching exact numeric chars/sec values in Dev Mode.
enum TypingSpeedPreset {
  slow(TypingSmoother.slowSpeedCps),
  normal(TypingSmoother.normalSpeedCps),
  fast(TypingSmoother.fastSpeedCps);

  final int charsPerSecond;
  const TypingSpeedPreset(this.charsPerSecond);
}

/// Grapheme-aware streaming buffer that emits smooth typewriter slices without
/// splitting Vietnamese combining marks or emoji ZWJ sequences.
///
/// Uses a sliding read cursor + bounded prefix window so large bursts stay
/// near-linear instead of re-scanning the entire buffer on every 33ms tick.
class TypingSmoother {
  /// ~30 fps cadence keeps high speeds smooth without starving pointer/scroll events.
  static const Duration tickInterval = Duration(milliseconds: 33);

  static const int minSpeedCps = 100;
  static const int slowSpeedCps = 300;
  static const int normalSpeedCps = 600;
  static const int fastSpeedCps = 900;
  static const int maxSpeedCps = 1000;
  static const int defaultSpeedCps = normalSpeedCps;

  static const int _compactThreshold = 4096;
  static const int _windowCodeUnits = 1024;

  String _pending = '';
  int _cursor = 0;
  final StringBuffer _incoming = StringBuffer();
  double _credit = 1.0;

  void _flushIncoming() {
    if (_incoming.isEmpty) return;
    if (_cursor > 0 && (_cursor >= _compactThreshold || _cursor >= _pending.length)) {
      _pending = _pending.substring(_cursor) + _incoming.toString();
      _cursor = 0;
    } else if (_cursor >= _pending.length) {
      _pending = _incoming.toString();
      _cursor = 0;
    } else {
      _pending = '$_pending${_incoming.toString()}';
    }
    _incoming.clear();
  }

  bool get isEmpty => _incoming.isEmpty && _cursor >= _pending.length;

  bool get isNotEmpty => !isEmpty;

  int get pendingCodeUnits => (_pending.length - _cursor) + _incoming.length;

  /// Strictly clamps any custom typing speed to `[minSpeedCps, maxSpeedCps]`.
  static int clampSpeedCps(int cps) => cps.clamp(minSpeedCps, maxSpeedCps);

  /// Returns the matching preset when [cps] equals Slow/Normal/Fast exactly.
  static TypingSpeedPreset? presetForCps(int cps) {
    final clamped = clampSpeedCps(cps);
    for (final preset in TypingSpeedPreset.values) {
      if (preset.charsPerSecond == clamped) return preset;
    }
    return null;
  }

  void append(String chunk) {
    if (chunk.isEmpty) return;
    _incoming.write(chunk);
  }

  void clear() {
    _pending = '';
    _cursor = 0;
    _incoming.clear();
    _credit = 1.0;
  }

  /// Legacy backlog-based step sizing helper kept for compatibility and tests.
  static int computeStepSize(int pendingGraphemes) {
    if (pendingGraphemes <= 24) return 1;
    if (pendingGraphemes <= 80) return 2;
    if (pendingGraphemes <= 200) return 4;
    if (pendingGraphemes <= 500) return 8;
    return (pendingGraphemes / 32).ceil().clamp(12, 48);
  }

  /// Pops the next smooth slice of complete grapheme clusters paced at
  /// [speedCps] characters per second (with gentle catch-up for large bursts).
  String popNextSlice({int speedCps = defaultSpeedCps}) {
    _flushIncoming();
    final remaining = _pending.length - _cursor;
    if (remaining <= 0) {
      clear();
      return '';
    }

    final effectiveCps = clampSpeedCps(speedCps);
    final backlogBoost = remaining <= 160
        ? 1.0
        : (remaining / 160.0).clamp(1.0, 3.0);
    _credit +=
        (effectiveCps * (tickInterval.inMilliseconds / 1000.0)) * backlogBoost;

    if (_credit < 1.0) return '';

    final end = (_cursor + _windowCodeUnits).clamp(_cursor, _pending.length);
    final window = _pending.substring(_cursor, end);
    final chars = window.characters;
    final availableGraphemes = chars.length;
    if (availableGraphemes == 0) {
      clear();
      return '';
    }

    final step = _credit.floor().clamp(1, availableGraphemes);
    _credit = (_credit - step).clamp(0.0, 12.0);

    final slice = step >= availableGraphemes
        ? window
        : chars.take(step).toString();
    _cursor += slice.length;

    if (_cursor >= _pending.length) {
      _pending = '';
      _cursor = 0;
    } else if (_cursor >= _compactThreshold) {
      _pending = _pending.substring(_cursor);
      _cursor = 0;
    }
    return slice;
  }
}
