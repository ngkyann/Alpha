import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

/// Image bytes read from the system clipboard.
class ClipboardImagePayload {
  final Uint8List bytes;
  final String name;
  final String mimeType;

  const ClipboardImagePayload({
    required this.bytes,
    required this.name,
    required this.mimeType,
  });
}

/// Zero-dependency bridge to read copied image bytes from the OS clipboard
/// on supported native platforms (Android & Windows).
class ClipboardImageBridge {
  ClipboardImageBridge._();

  static const MethodChannel _channel = MethodChannel('alpha/clipboard');
  static const int maxImageBytes = 10 * 1024 * 1024; // 10 MB safety cap

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.windows);

  /// Reads an image from the OS clipboard if present, or returns `null`.
  static Future<ClipboardImagePayload?> readImage() async {
    if (!isSupported) return null;
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getClipboardImage',
      );
      if (raw == null) return null;
      final rawBytes = raw['bytes'];
      if (rawBytes is! Uint8List || rawBytes.isEmpty) return null;
      if (rawBytes.length > maxImageBytes) return null;
      final mime = (raw['mimeType'] ?? 'image/png').toString();
      final ext = switch (mime.toLowerCase()) {
        'image/jpeg' || 'image/jpg' => 'jpg',
        'image/webp' => 'webp',
        'image/gif' => 'gif',
        'image/bmp' => 'bmp',
        _ => 'png',
      };
      final rawName = (raw['name'] ?? '').toString().trim();
      final name = rawName.isNotEmpty
          ? rawName
          : 'paste_${DateTime.now().millisecondsSinceEpoch}.$ext';
      return ClipboardImagePayload(
        bytes: rawBytes,
        name: name,
        mimeType: mime,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
