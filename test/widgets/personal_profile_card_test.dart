import 'package:alpha/services/settings_service.dart';
import 'package:alpha/widgets/personal_profile_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  testWidgets(
    'PersonalProfileCard defaults use-in-chat OFF, supports add/edit/delete, and persists switches',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestApp(
          child: const Scaffold(
            body: SingleChildScrollView(child: PersonalProfileCard()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final settings = SettingsService();
      expect(await settings.getPersonalGreetingEnabled(), isTrue);
      expect(await settings.getUsePersonalProfileInChat(), isFalse);

      // Add a profile note manually.
      await tester.tap(find.byKey(const ValueKey('personal-profile-add-btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('profile-dialog-text-field')),
        'Builds Flutter multiplatform apps',
      );
      await tester.tap(find.byKey(const ValueKey('profile-dialog-save-btn')));
      await tester.pumpAndSettle();

      expect(find.text('Builds Flutter multiplatform apps'), findsOneWidget);

      // Toggle opt-in chat usage ON and confirm persistence.
      await tester.tap(find.byKey(const ValueKey('use-personal-profile-switch')));
      await tester.pumpAndSettle();
      expect(await settings.getUsePersonalProfileInChat(), isTrue);

      // Edit the created note.
      final editBtn = find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('profile-edit-'),
      );
      await tester.tap(editBtn.first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('profile-dialog-text-field')),
        'Builds Flutter + Dart apps',
      );
      await tester.tap(find.byKey(const ValueKey('profile-dialog-save-btn')));
      await tester.pumpAndSettle();
      expect(find.text('Builds Flutter + Dart apps'), findsOneWidget);

      // Delete the note cleanly.
      final deleteBtn = find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('profile-delete-'),
      );
      await tester.tap(deleteBtn.first);
      await tester.pumpAndSettle();
      expect(find.text('Builds Flutter + Dart apps'), findsNothing);
    },
  );
}
