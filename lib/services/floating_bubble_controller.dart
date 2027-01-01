import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import 'settings_service.dart';

/// 3-step interaction state machine for Alpha's floating chat bubble:
/// `tucked` (after idle timeout, dimmed & edge-docked) ->
/// tap #1 -> `awake` (full brightness, timer reset) ->
/// tap #2 -> `expanded` (mini chat window open, timer paused).
enum BubbleVisualState { tucked, awake, expanded }

enum BubbleEdge { left, right }

/// Manages floating bubble visibility, position snapping, auto-tuck timer, and
/// wake-word expansion across all platforms.
class FloatingBubbleController extends ChangeNotifier {
  static const int minAutoTuckSeconds = 2;
  static const int maxAutoTuckSeconds = 30;
  static final FloatingBubbleController instance = FloatingBubbleController();

  bool _enabled = false;
  BubbleVisualState _state = BubbleVisualState.awake;
  BubbleEdge _edge = BubbleEdge.right;
  double _yFraction = 0.62;
  bool _isDragging = false;
  bool _overDismissZone = false;
  int _autoTuckSeconds = AssistantDefaults.bubbleAutoTuckSeconds;
  String? _activeConversationId;
  bool _isTemporaryChat = true;
  String _activeTitle = 'Alpha';
  bool _nativeOverlayActive = false;
  bool _appInForeground = false;
  Timer? _tuckTimer;

  bool get enabled => _enabled;
  BubbleVisualState get state => _state;
  BubbleEdge get edge => _edge;
  double get yFraction => _yFraction;
  bool get isDragging => _isDragging;
  bool get overDismissZone => _overDismissZone;
  int get autoTuckSeconds => _autoTuckSeconds;
  String? get activeConversationId => _activeConversationId;
  bool get isTemporaryChat => _isTemporaryChat;
  String get activeTitle => _activeTitle;
  bool get nativeOverlayActive => _nativeOverlayActive;
  bool get appInForeground => _appInForeground;

  /// Marks whether the Alpha app UI is currently visible in the foreground.
  /// When `true`, the floating bubble hides automatically so it never covers
  /// in-app screens.
  void setAppInForeground(bool inForeground) {
    if (_appInForeground == inForeground) return;
    _appInForeground = inForeground;
    if (inForeground) {
      _cancelTuckTimer();
      _isDragging = false;
      _overDismissZone = false;
      if (_state == BubbleVisualState.expanded) {
        _state = BubbleVisualState.awake;
      }
    } else if (_enabled && _state == BubbleVisualState.awake) {
      _restartTuckTimer();
    }
    notifyListeners();
  }

  void setNativeOverlayActive(bool active) {
    if (_nativeOverlayActive == active) return;
    _nativeOverlayActive = active;
    notifyListeners();
  }

  /// Updates the conversation context carried by the floating bubble:
  /// - Lobby (`conversationId == null`) or wake-word launch -> **Temporary 24h chat**
  /// - Inside an active conversation -> continues that exact conversation.
  void setConversationContext({
    String? conversationId,
    required bool isTemporaryChat,
    String? title,
  }) {
    final normalizedId =
        (conversationId == null || conversationId.trim().isEmpty)
        ? null
        : conversationId.trim();
    _activeConversationId = normalizedId;
    _isTemporaryChat = normalizedId == null ? true : isTemporaryChat;
    _activeTitle = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : (_isTemporaryChat ? 'Temp Chat (24h)' : 'Alpha');
    notifyListeners();
  }

  /// Loads persisted bubble preferences from [SettingsService].
  Future<void> syncFromSettings([SettingsService? settings]) async {
    final svc = settings ?? SettingsService();
    final enabled = await svc.getBubbleEnabled();
    final tuckSec = await svc.getBubbleAutoTuckSeconds();
    configure(enabled: enabled, autoTuckSeconds: tuckSec);
  }

  void configure({bool? enabled, int? autoTuckSeconds}) {
    var changed = false;
    var tuckChanged = false;
    if (autoTuckSeconds != null) {
      final clamped = autoTuckSeconds.clamp(
        minAutoTuckSeconds,
        maxAutoTuckSeconds,
      );
      if (clamped != _autoTuckSeconds) {
        _autoTuckSeconds = clamped;
        changed = true;
        tuckChanged = true;
      }
    }
    if (enabled != null && enabled != _enabled) {
      _enabled = enabled;
      changed = true;
      if (_enabled) {
        _state = BubbleVisualState.awake;
        _restartTuckTimer();
      } else {
        _cancelTuckTimer();
        _state = BubbleVisualState.awake;
        _isDragging = false;
        _overDismissZone = false;
      }
    } else if (tuckChanged &&
        _enabled &&
        _state == BubbleVisualState.awake &&
        !_isDragging) {
      _restartTuckTimer();
    }
    if (changed) notifyListeners();
  }

  /// Primary 2-tap handler:
  /// - `tucked` -> `awake` (does NOT open chat; resets auto-tuck timer)
  /// - `awake` -> `expanded` (opens mini chat; pauses auto-tuck timer)
  /// - `expanded` -> `awake` (collapses mini chat; restarts auto-tuck timer)
  void handleTap() {
    if (!_enabled) return;
    switch (_state) {
      case BubbleVisualState.tucked:
        _state = BubbleVisualState.awake;
        _restartTuckTimer();
      case BubbleVisualState.awake:
        _state = BubbleVisualState.expanded;
        _cancelTuckTimer();
      case BubbleVisualState.expanded:
        _state = BubbleVisualState.awake;
        _restartTuckTimer();
    }
    notifyListeners();
  }

  /// Collapses the expanded mini chat back to an awake bubble.
  void collapse() {
    if (!_enabled || _state != BubbleVisualState.expanded) return;
    _state = BubbleVisualState.awake;
    _restartTuckTimer();
    notifyListeners();
  }

  /// Wake-word shortcut: enables as a **Temporary 24h chat** and jumps straight
  /// to `expanded` (bypassing the 2-tap wake -> open sequence).
  void openFromWakeWord() {
    _enabled = true;
    _isDragging = false;
    _overDismissZone = false;
    _activeConversationId = null;
    _isTemporaryChat = true;
    _activeTitle = 'Temp Chat (24h)';
    _state = BubbleVisualState.expanded;
    _cancelTuckTimer();
    notifyListeners();
  }

  /// Dismisses/hides the floating bubble (e.g., dropped onto bottom `×` zone).
  void dismiss() {
    _cancelTuckTimer();
    _enabled = false;
    _isDragging = false;
    _overDismissZone = false;
    _state = BubbleVisualState.awake;
    notifyListeners();
  }

  void startDrag() {
    if (!_enabled) return;
    _isDragging = true;
    _state = BubbleVisualState.awake;
    _cancelTuckTimer();
    notifyListeners();
  }

  void updateDrag({
    required double yFraction,
    required bool overDismissZone,
  }) {
    if (!_enabled) return;
    _yFraction = yFraction.clamp(0.08, 0.88);
    _overDismissZone = overDismissZone;
    notifyListeners();
  }

  void endDrag({
    required BubbleEdge snappedEdge,
    required bool shouldDismiss,
  }) {
    if (!_enabled || !_isDragging) return;
    _isDragging = false;
    if (shouldDismiss) {
      dismiss();
      return;
    }
    _edge = snappedEdge;
    _overDismissZone = false;
    _state = BubbleVisualState.awake;
    _restartTuckTimer();
    notifyListeners();
  }

  /// Forces the idle tuck transition (used by timer and deterministic tests).
  void forceTuckForTimer() {
    if (!_enabled || _isDragging || _state != BubbleVisualState.awake) return;
    _state = BubbleVisualState.tucked;
    _cancelTuckTimer();
    notifyListeners();
  }

  void _restartTuckTimer() {
    _cancelTuckTimer();
    if (!_enabled || _isDragging || _state != BubbleVisualState.awake) return;
    _tuckTimer = Timer(Duration(seconds: _autoTuckSeconds), forceTuckForTimer);
  }

  void _cancelTuckTimer() {
    _tuckTimer?.cancel();
    _tuckTimer = null;
  }

  @override
  void dispose() {
    _cancelTuckTimer();
    if (identical(this, instance)) return;
    super.dispose();
  }
}
