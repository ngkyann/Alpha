/// Web stub for SSRF validation (DNS resolution is unavailable in browsers).
abstract final class SsrfGuard {
  static bool isSafePublicUrlSync(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    var host = uri.host.toLowerCase().replaceAll(RegExp(r'^\[|\]$'), '');
    while (host.endsWith('.')) {
      host = host.substring(0, host.length - 1);
    }
    if (isBlockedHostname(host)) return false;
    if (isBlockedIpString(host)) return false;
    return true;
  }

  static Future<bool> isSafePublicUrlResolved(
    String rawUrl, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    return isSafePublicUrlSync(rawUrl);
  }

  static bool isBlockedHostname(String host) {
    return host.isEmpty ||
        host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local') ||
        host.endsWith('.internal') ||
        host == 'metadata.google.internal';
  }

  static bool isBlockedIpString(String host) {
    if (host == '::' || host == '::1' || host == '0.0.0.0') return true;
    final lower = host.toLowerCase();
    if (lower.startsWith('fc') ||
        lower.startsWith('fd') ||
        lower.startsWith('fe8') ||
        lower.startsWith('fe9') ||
        lower.startsWith('fea') ||
        lower.startsWith('feb') ||
        lower.startsWith('ff')) {
      return true;
    }
    if (lower.startsWith('::ffff:')) {
      return isBlockedIpString(lower.substring('::ffff:'.length));
    }
    final nonCanonicalV4 = _parseNonCanonicalIpv4(lower);
    if (nonCanonicalV4 != null) {
      return _isBlockedIpv4Bytes(nonCanonicalV4);
    }
    return false;
  }

  static List<int>? _parseNonCanonicalIpv4(String host) {
    // Reject decimal integer (e.g. 2130706433) and hex (e.g. 0x7f000001).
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
    // Shorthand IPv4 (e.g., 127.1 -> 127.0.0.1)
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
