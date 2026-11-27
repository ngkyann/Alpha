/// Creates a stable, non-cryptographic identifier for local cache namespaces.
///
/// The API key itself is never stored in a preference key. Two independent
/// 31-bit rolling hashes are combined to reduce accidental key collisions
/// compared with the previous single 32-bit hash. This is not a security hash.
class ApiKeyFingerprint {
  ApiKeyFingerprint._();

  static String of(String value) {
    var first = 0x811C9DC5 & 0x7FFFFFFF;
    var second = 0x9747B28C & 0x7FFFFFFF;

    for (final unit in value.codeUnits) {
      first = ((first ^ unit) * 0x01000193) & 0x7FFFFFFF;
      second = ((second * 33) ^ unit) & 0x7FFFFFFF;
    }

    return '${first.toRadixString(16).padLeft(8, '0')}'
        '${second.toRadixString(16).padLeft(8, '0')}';
  }
}
