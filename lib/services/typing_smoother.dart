import 'package:flutter/widgets.dart';

/// Grapheme-aware streaming buffer that emits smooth typewriter slices without
/// splitting Vietnamese combining marks or emoji ZWJ sequences.
class TypingSmoother {
  static const Duration tickInterval = Duration(milliseconds: 24);

  final StringBuffer _buffer = StringBuffer();

  bool get isEmpty => _buffer.isEmpty;

  bool get isNotEmpty => _buffer.isNotEmpty;

  int get pendingCodeUnits => _buffer.length;

  void append(String chunk) {
    if (chunk.isEmpty) return;
    _buffer.write(chunk);
  }

  void clear() {
    _buffer.clear();
  }

  /// Determines how many grapheme clusters to emit on the next frame tick,
  /// keeping short replies gentle while smoothly catching up on long responses.
  static int computeStepSize(int pendingGraphemes) {
    if (pendingGraphemes <= 24) return 1;
    if (pendingGraphemes <= 80) return 2;
    if (pendingGraphemes <= 200) return 4;
    if (pendingGraphemes <= 500) return 8;
    return (pendingGraphemes / 32).ceil().clamp(12, 48);
  }

  /// Pops the next smooth slice of complete grapheme clusters.
  String popNextSlice() {
    if (_buffer.isEmpty) return '';
    final full = _buffer.toString();
    final chars = full.characters;
    final total = chars.length;
    if (total == 0) {
      _buffer.clear();
      return '';
    }
    final step = computeStepSize(total);
    if (step >= total) {
      _buffer.clear();
      return full;
    }
    final slice = chars.take(step).toString();
    _buffer
      ..clear()
      ..write(full.substring(slice.length));
    return slice;
  }
}
