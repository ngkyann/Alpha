import 'package:alpha/core/app_uuid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final uuidV4Regex = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  test('AppUuid.v4() produces valid RFC 4122 version 4 UUIDs', () {
    for (var i = 0; i < 100; i++) {
      final id = AppUuid.v4();
      expect(id.length, 36);
      expect(
        uuidV4Regex.hasMatch(id),
        isTrue,
        reason: 'Invalid UUID v4 format: $id',
      );
    }
  });

  test('AppUuid.v4() generates unique values across 10,000 samples', () {
    const count = 10000;
    final seen = <String>{};
    for (var i = 0; i < count; i++) {
      seen.add(AppUuid.v4());
    }
    expect(seen.length, count);
  });
}
