import 'dart:async';
import 'dart:io';

/// Native IO SSRF guard validating URL schemes, canonical/non-canonical IPv4,
/// IPv6 private/link-local/mapped ranges, and resolved DNS records.
abstract final class SsrfGuard {
  static bool isSafePublicUrlSync(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    final host = _normalizeHost(uri.host);
    if (_isBlockedHostname(host)) return false;

    final nonCanonicalV4 = _parseNonCanonicalIpv4(host);
    if (nonCanonicalV4 != null) {
      return !_isBlockedIpv4Bytes(nonCanonicalV4);
    }

    final parsedIp = InternetAddress.tryParse(host);
    if (parsedIp != null) {
      return !_isBlockedAddress(parsedIp);
    }
    return true;
  }

  /// Resolves DNS records for [rawUrl] and guarantees EVERY resolved IP is public.
  static Future<bool> isSafePublicUrlResolved(
    String rawUrl, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (!isSafePublicUrlSync(rawUrl)) return false;
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return false;
    final host = _normalizeHost(uri.host);

    if (_parseNonCanonicalIpv4(host) != null ||
        InternetAddress.tryParse(host) != null) {
      return true;
    }

    try {
      final addresses = await InternetAddress.lookup(host).timeout(timeout);
      if (addresses.isEmpty) return false;
      for (final addr in addresses) {
        if (_isBlockedAddress(addr)) return false;
      }
      return true;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  static String _normalizeHost(String raw) {
    var host = raw.trim().toLowerCase().replaceAll(RegExp(r'^\[|\]$'), '');
    while (host.endsWith('.')) {
      host = host.substring(0, host.length - 1);
    }
    return host;
  }

  static bool _isBlockedHostname(String host) {
    return host.isEmpty ||
        host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local') ||
        host.endsWith('.internal') ||
        host == 'metadata.google.internal';
  }

  static bool _isBlockedAddress(InternetAddress address) {
    final bytes = address.rawAddress;
    if (address.type == InternetAddressType.IPv4 && bytes.length == 4) {
      return _isBlockedIpv4Bytes(bytes);
    }
    if (address.type == InternetAddressType.IPv6 && bytes.length == 16) {
      // Unspecified `::`
      if (bytes.every((b) => b == 0)) return true;
      // Loopback `::1`
      if (bytes.sublist(0, 15).every((b) => b == 0) && bytes[15] == 1) {
        return true;
      }
      // IPv4-mapped IPv6 `::ffff:a.b.c.d`
      final isV4Mapped =
          bytes.sublist(0, 10).every((b) => b == 0) &&
          bytes[10] == 0xff &&
          bytes[11] == 0xff;
      if (isV4Mapped) {
        return _isBlockedIpv4Bytes(bytes.sublist(12, 16));
      }
      // Unique local addresses `fc00::/7`
      if ((bytes[0] & 0xfe) == 0xfc) return true;
      // Link-local `fe80::/10`
      if (bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80) return true;
      // Multicast `ff00::/8`
      if (bytes[0] == 0xff) return true;
    }
    return false;
  }

  static List<int>? _parseNonCanonicalIpv4(String host) {
    if (RegExp(r'^\d+$').hasMatch(host)) {
      final value = int.tryParse(host);
      if (value == null || value < 0 || value > 0xffffffff) return null;
      return [
        (value >> 24) & 0xff,
        (value >> 16) & 0xff,
        (value >> 8) & 0xff,
        value & 0xff,
      ];
    }
    if (RegExp(r'^0x[0-9a-f]+$').hasMatch(host)) {
      final value = int.tryParse(host.substring(2), radix: 16);
      if (value == null || value < 0 || value > 0xffffffff) return null;
      return [
        (value >> 24) & 0xff,
        (value >> 16) & 0xff,
        (value >> 8) & 0xff,
        value & 0xff,
      ];
    }
    final parts = host.split('.');
    if (parts.length < 2 || parts.length > 4) return null;
    final parsed = <int>[];
    for (final part in parts) {
      if (part.isEmpty) return null;
      int? value;
      if (part.startsWith('0x')) {
        value = int.tryParse(part.substring(2), radix: 16);
      } else if (part.length > 1 && part.startsWith('0')) {
        value = int.tryParse(part.substring(1), radix: 8);
      } else if (RegExp(r'^\d+$').hasMatch(part)) {
        value = int.tryParse(part);
      }
      if (value == null || value < 0) return null;
      parsed.add(value);
    }
    if (parsed.length == 4) {
      if (parsed.any((v) => v > 255)) return null;
      return parsed;
    }
    if (parsed.length == 2 && parsed[0] <= 255 && parsed[1] <= 0xffffff) {
      return [
        parsed[0],
        (parsed[1] >> 16) & 0xff,
        (parsed[1] >> 8) & 0xff,
        parsed[1] & 0xff,
      ];
    }
    if (parsed.length == 3 &&
        parsed[0] <= 255 &&
        parsed[1] <= 255 &&
        parsed[2] <= 0xffff) {
      return [
        parsed[0],
        parsed[1],
        (parsed[2] >> 8) & 0xff,
        parsed[2] & 0xff,
      ];
    }
    return null;
  }

  static bool _isBlockedIpv4Bytes(List<int> b) {
    final a = b[0];
    final c = b[1];
    if (a == 0 || a == 10 || a == 127) return true;
    if (a == 100 && c >= 64 && c <= 127) return true; // CGNAT
    if (a == 169 && c == 254) return true; // Link-local / cloud metadata
    if (a == 172 && c >= 16 && c <= 31) return true; // RFC1918
    if (a == 192 && c == 168) return true; // RFC1918
    if (a >= 224) return true; // Multicast & reserved
    return false;
  }
}
