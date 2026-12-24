import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

import 'floating_bubble_controller.dart';
import 'settings_service.dart';

enum WakeWordStatus {
  disabled,
  modelNotBundled,
  permissionDenied,
  listening,
  unsupportedPlatform,
}

/// Platform bridge contract for optional native overlay / `sherpa_onnx` wake
/// word engines. Gracefully falls back when native plugins or KWS model binaries
/// are not yet bundled.
class WakeWordService {
  static const MethodChannel _overlayChannel = MethodChannel('alpha/overlay');
  static const MethodChannel _wakeChannel = MethodChannel('alpha/wakeword');

  /// Validates that [phrase] is ASCII English letters/spaces with >= 2 words.
  static bool isValidEnglishPhrase(String phrase) {
    return SettingsService.isValidWakeWordPhrase(phrase);
  }

  /// Converts an English wake phrase (e.g. `"Hey Alpha"`) into a deterministic
  /// `sherpa_onnx` `keywords.txt` line using either a provided `tokensMap` or
  /// uppercase whitespace-separated word/subword fallback markers.
  static String formatKeywordsLine(
    String phrase, {
    Map<String, String>? bpeTokensMap,
    double boostingScore = 1.5,
    double triggeringThreshold = 0.25,
  }) {
    final normalized = phrase.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (!isValidEnglishPhrase(normalized)) {
      throw FormatException(
        'Wake word must contain at least 2 ASCII English words: "$phrase"',
      );
    }

    final words = normalized.toUpperCase().split(' ');
    final encodedTokens = words.map((word) {
      final mapped = bpeTokensMap?[word];
      if (mapped != null && mapped.trim().isNotEmpty) {
        return mapped.trim();
      }
      return '▁$word';
    }).join(' ');

    return '$encodedTokens :${boostingScore.toStringAsFixed(1)} #${triggeringThreshold.toStringAsFixed(2)} @$normalized';
  }

  static String buildKeywordsFileContent(
    String phrase, {
    Map<String, String>? bpeTokensMap,
  }) {
    return '${formatKeywordsLine(phrase, bpeTokensMap: bpeTokensMap)}\n';
  }

  /// Honest per-OS background wake-word support description.
  static String platformCapabilityNote({required bool isVi}) {
    if (kIsWeb) {
      return isVi
          ? 'Web: chỉ nghe được khi tab trình duyệt đang mở (cần quyền micro).'
          : 'Web: listens only while the browser tab stays open (mic permission required).';
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android =>
        isVi
            ? 'Android: hỗ trợ chạy nền qua Foreground Service micro (cần quyền micro và tắt tối ưu pin).'
            : 'Android: supports background listening via a microphone Foreground Service.',
      TargetPlatform.iOS =>
        isVi
            ? 'iOS: không hỗ trợ nghe nền — chỉ hoạt động khi app mở; khuyến nghị dùng Siri Shortcuts.'
            : 'iOS: background listening is blocked by Apple — use foreground mode or Siri Shortcuts.',
      _ =>
        isVi
            ? 'Desktop: hoạt động ổn định khi Alpha đang mở trên máy tính.'
            : 'Desktop: runs while Alpha stays open in the foreground or tray.',
    };
  }

  /// Probes whether native OS overlay & KWS model binaries are bundled.
  static Future<WakeWordStatus> checkStatus({required bool enabled}) async {
    if (!enabled) return WakeWordStatus.disabled;
    try {
      final raw = await _wakeChannel.invokeMethod<String>('status');
      return switch (raw) {
        'listening' => WakeWordStatus.listening,
        'permission_denied' => WakeWordStatus.permissionDenied,
        'unsupported' => WakeWordStatus.unsupportedPlatform,
        _ => WakeWordStatus.modelNotBundled,
      };
    } on MissingPluginException {
      return WakeWordStatus.modelNotBundled;
    } on PlatformException {
      return WakeWordStatus.modelNotBundled;
    }
  }

  /// Attempts to start/stop an optional native Android/Desktop overlay service.
  static Future<bool> syncNativeOverlay({required bool enabled}) async {
    if (kIsWeb) return false;
    try {
      final result = await _overlayChannel.invokeMethod<bool>(
        enabled ? 'show' : 'hide',
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Triggers the bubble straight into `expanded` state when a wake word fires.
  static void onWakeWordDetected() {
    FloatingBubbleController.instance.openFromWakeWord();
  }
}
