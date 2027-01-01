import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/locale_manager.dart';
import 'floating_bubble_controller.dart';
import 'settings_service.dart';

enum WakeWordStatus {
  disabled,
  modelNotBundled,
  permissionDenied,
  listening,
  unsupportedPlatform,
}

enum MicPermissionResult {
  granted,
  denied,
  permanentlyDenied,
  unsupported,
}

/// Platform bridge contract for native OS floating overlay (`SYSTEM_ALERT_WINDOW`)
/// and optional `sherpa_onnx` wake word engines, including permission prompts and
/// automatic redirects to OS Settings.
class WakeWordService {
  static const MethodChannel _overlayChannel = MethodChannel('alpha/overlay');
  static const MethodChannel _wakeChannel = MethodChannel('alpha/wakeword');

  /// True on platforms where Alpha runs an OS-level floating overlay above other apps.
  static bool get supportsNativeOverlay =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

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

  /// Checks whether Android overlay permission (`SYSTEM_ALERT_WINDOW`) is granted.
  static Future<bool> hasOverlayPermission() async {
    if (!supportsNativeOverlay) return false;
    try {
      return await _overlayChannel.invokeMethod<bool>('hasOverlayPermission') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens the OS overlay permission screen so the user can grant Draw Over Other Apps.
  static Future<bool> requestOverlayPermission() async {
    if (!supportsNativeOverlay) return false;
    try {
      return await _overlayChannel.invokeMethod<bool>(
            'requestOverlayPermission',
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Checks whether microphone permission is granted on Android.
  static Future<bool> hasMicPermission() async {
    if (kIsWeb) return false;
    try {
      return await _wakeChannel.invokeMethod<bool>('hasMicPermission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Requests microphone permission; automatically redirects to OS Settings if
  /// permanently denied or on desktop platforms where system settings control mic access.
  static Future<MicPermissionResult> requestMicPermission() async {
    if (kIsWeb) return MicPermissionResult.unsupported;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final raw = await _wakeChannel.invokeMethod<String>(
          'requestMicPermission',
        );
        return switch (raw) {
          'granted' => MicPermissionResult.granted,
          'permanently_denied' => MicPermissionResult.permanentlyDenied,
          _ => MicPermissionResult.denied,
        };
      } on MissingPluginException {
        return MicPermissionResult.unsupported;
      } on PlatformException {
        return MicPermissionResult.denied;
      }
    }
    return MicPermissionResult.unsupported;
  }

  /// Opens OS privacy/app settings for microphone or overlay permissions.
  static Future<void> openMicPermissionSettings() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _wakeChannel.invokeMethod<bool>('openMicSettings');
        return;
      } catch (_) {}
    }
    final uri = switch (defaultTargetPlatform) {
      TargetPlatform.windows => Uri.parse('ms-settings:privacy-microphone'),
      TargetPlatform.macOS => Uri.parse(
        'x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone',
      ),
      TargetPlatform.iOS => Uri.parse('app-settings:'),
      _ => null,
    };
    if (uri != null) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }

  /// Registers callbacks invoked by the native Android OS overlay bubble:
  /// - `onOpen`: user tapped `Open` to jump into the full Alpha app.
  /// - `onSendMessage`: user sent a Zalo-style chat prompt right inside the bubble.
  /// - `onHoldDisabled`: user held the bubble for 5s to disable it in Settings.
  static void setOverlayHandlers({
    required void Function({String? conversationId, required bool isTempChat})
    onOpen,
    Future<void> Function({
      required String prompt,
      String? conversationId,
      required bool isTempChat,
    })? onSendMessage,
    Future<void> Function()? onHoldDisabled,
  }) {
    if (!supportsNativeOverlay) return;
    _overlayChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onOpenFromBubble':
          if (call.arguments is Map) {
            final map = Map<String, dynamic>.from(call.arguments as Map);
            final convId = map['conversationId']?.toString();
            final isTemp =
                map['isTempChat'] as bool? ?? (convId == null || convId.isEmpty);
            onOpen(conversationId: convId, isTempChat: isTemp);
          }
        case 'onOverlaySendMessage':
          if (onSendMessage != null && call.arguments is Map) {
            final map = Map<String, dynamic>.from(call.arguments as Map);
            final prompt = (map['prompt'] ?? '').toString().trim();
            final convId = map['conversationId']?.toString();
            final isTemp =
                map['isTempChat'] as bool? ?? (convId == null || convId.isEmpty);
            if (prompt.isNotEmpty) {
              await onSendMessage(
                prompt: prompt,
                conversationId: convId,
                isTempChat: isTemp,
              );
            }
          }
        case 'onOverlayHoldDisabled':
          if (onHoldDisabled != null) {
            await onHoldDisabled();
          }
      }
    });
  }

  /// Backward-compatible single-callback wrapper for native bubble open events.
  static void setOpenFromBubbleHandler(
    void Function({String? conversationId, required bool isTempChat}) handler,
  ) {
    setOverlayHandlers(onOpen: handler);
  }

  /// Pushes a complete or streaming assistant message update to the Android OS
  /// floating chat bubble panel.
  static Future<void> pushOverlayReply({
    required String text,
    required bool isDone,
    bool isError = false,
  }) async {
    if (!supportsNativeOverlay) return;
    try {
      await _overlayChannel.invokeMethod<void>('updateOverlayReply', {
        'text': text,
        'isDone': isDone,
        'isError': isError,
      });
    } on MissingPluginException {
      // Ignore in tests or unsupported builds.
    } on PlatformException {
      // Ignore transient overlay teardown race.
    }
  }

  /// Consumes a pending launch intent if Alpha was brought back via the OS bubble.
  static Future<({String? conversationId, bool isTempChat})?>
  consumePendingBubbleLaunch() async {
    if (!supportsNativeOverlay) return null;
    try {
      final raw = await _overlayChannel.invokeMethod<Map>(
        'consumePendingLaunch',
      );
      if (raw == null) return null;
      final convId = raw['conversationId']?.toString();
      final isTemp =
          raw['isTempChat'] as bool? ?? (convId == null || convId.isEmpty);
      return (conversationId: convId, isTempChat: isTemp);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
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

  /// Starts or stops the true Android system overlay service (`SYSTEM_ALERT_WINDOW`).
  /// When [enabled] is `true` and permission is granted, minimizes the app cleanly
  /// (`minimizeApp: true`) so the bubble floats immediately above other apps.
  static Future<bool> syncNativeOverlay({
    required bool enabled,
    String? conversationId,
    bool? isTempChat,
    String? title,
    int? autoTuckSeconds,
    bool minimizeApp = true,
  }) async {
    if (kIsWeb) return false;
    try {
      if (!enabled) {
        final hidden = await _overlayChannel.invokeMethod<bool>('hide') ?? false;
        FloatingBubbleController.instance.setNativeOverlayActive(false);
        return hidden;
      }
      final isVi = LocaleManager().locale.value.languageCode == 'vi';
      final result = await _overlayChannel.invokeMethod<bool>('show', {
        'conversationId': conversationId,
        'isTempChat': isTempChat ?? (conversationId == null || conversationId.isEmpty),
        'isVi': isVi,
        'title': title,
        'autoTuckSeconds': autoTuckSeconds ?? FloatingBubbleController.instance.autoTuckSeconds,
        'minimizeApp': minimizeApp,
      });
      final started = result ?? false;
      FloatingBubbleController.instance.setNativeOverlayActive(started);
      return started;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Triggers the bubble straight into `expanded` state as a **Temp Chat (24h)**
  /// when a wake word fires.
  static void onWakeWordDetected() {
    FloatingBubbleController.instance.openFromWakeWord();
    if (supportsNativeOverlay) {
      final isVi = LocaleManager().locale.value.languageCode == 'vi';
      syncNativeOverlay(
        enabled: true,
        conversationId: null,
        isTempChat: true,
        title: isVi ? 'Chat tạm (24h)' : 'Temp Chat (24h)',
        minimizeApp: false,
      );
    }
  }
}
