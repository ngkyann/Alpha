/// Creates a stable, non-cryptographic identifier for local cache namespaces.
///
/// Uses 16-bit-split multiplication so Web (IEEE-754 53-bit safe integers) and
/// Native (64-bit integers) produce identical 62-bit rolling fingerprints.
class ApiKeyFingerprint {
  ApiKeyFingerprint._();

  static int _mulMasked31(int a, int b) {
    final aLo = a & 0xFFFF;
    final aHi = (a >> 16) & 0x7FFF;
    final bLo = b & 0xFFFF;
    final bHi = (b >> 16) & 0xFFFF;
    final mid = (aLo * bHi + aHi * bLo) & 0x7FFF;
    return (aLo * bLo + (mid << 16)) & 0x7FFFFFFF;
  }

  static String of(String value) {
    var first = 0x811C9DC5 & 0x7FFFFFFF;
    var second = 0x9747B28C & 0x7FFFFFFF;

    for (final unit in value.codeUnits) {
      first = _mulMasked31(first ^ unit, 0x01000193);
      second = ((second * 33) ^ unit) & 0x7FFFFFFF;
    }

    return '${first.toRadixString(16).padLeft(8, '0')}'
        '${second.toRadixString(16).padLeft(8, '0')}';
  }
}
