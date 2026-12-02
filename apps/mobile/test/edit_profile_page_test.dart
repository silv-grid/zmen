import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';

import 'helpers/fake_app_services.dart';

const _loaded = EditProfileData(
  name: 'Marcus Vance',
  age: '35',
  address: '742 Evergreen Terrace',
  email: 'marcus@example.com',
);

/// Pushes the page so Cancel has something to pop to.
Future<void> _pump(
  WidgetTester tester, {
  EditProfileLoader? load,
  EditProfileSaver? save,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EditProfilePage(
                  loadProfile: load ?? () async => _loaded,
                  saveProfile: save ?? (_) async {},
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppInputField && w.label == label),
  matching: find.byType(TextField),
);

bool _saveEnabled(WidgetTester tester) {
  final button = tester.widget<PrimaryButton>(find.byType(PrimaryButton));
  return button.onPressed != null && !button.loading;
}

Future<void> _tapSave(WidgetTester tester) async {
  await tester.tap(find.text('Save Changes'));
  await tester.pump();
}

void main() {
  testWidgets('shows the loaded values', (tester) async {
    await _pump(tester);

    expect(find.text('Marcus Vance'), findsOneWidget);
    expect(find.text('35'), findsOneWidget);
    expect(find.text('742 Evergreen Terrace'), findsOneWidget);
    expect(find.text('marcus@example.com'), findsOneWidget);
    expect(_saveEnabled(tester), isTrue);
  });

  testWidgets('email is read-only', (tester) async {
    await _pump(tester);

    final email = tester.widget<TextField>(_field('Email Address'));
    expect(email.readOnly, isTrue);

    await tester.enterText(_field('Email Address'), 'other@example.com');
    await tester.pump();
    expect(find.text('marcus@example.com'), findsOneWidget);
  });

  testWidgets('has no photo, DOB, sex or insurance fields', (tester) async {
    await _pump(tester);

    for (final text in [
      'Change Photo',
      'Date of Birth',
      'Biological Sex at Birth',
      'Preferred In-Network Insurance',
      'Insurance',
    ]) {
      expect(find.textContaining(text), findsNothing, reason: text);
    }
    expect(find.byType(CircleAvatar), findsNothing);
    expect(find.byType(TextField), findsNWidgets(4));
  });

  testWidgets('saves the trimmed values, age as a string', (tester) async {
    final saved = <EditProfileData>[];
    await _pump(tester, save: (d) async => saved.add(d));

    await tester.enterText(_field('Username'), '  Ada Lovelace  ');
    await tester.enterText(_field('Age'), ' 36 ');
    await tester.enterText(_field('Address'), '  1 Main St ');
    await tester.pump();
    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(saved, hasLength(1));
    expect(saved.single.name, 'Ada Lovelace');
    expect(saved.single.age, '36');
    expect(saved.single.address, '1 Main St');
    // ELE-104: a confirmed save returns to the page that opened the editor.
    expect(find.byType(EditProfilePage), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('an empty age is allowed and saved as an empty string', (
    tester,
  ) async {
    final saved = <EditProfileData>[];
    await _pump(tester, save: (d) async => saved.add(d));

    await tester.enterText(_field('Age'), '');
    await tester.pump();
    expect(_saveEnabled(tester), isTrue);
    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(saved.single.age, '');
  });

  testWidgets('an empty username disables Save with an inline error', (
    tester,
  ) async {
    await _pump(tester);

    await tester.enterText(_field('Username'), '   ');
    await tester.pump();

    expect(find.text('Enter a username.'), findsOneWidget);
    expect(_saveEnabled(tester), isFalse);
  });

  testWidgets('an age outside 1-120 or not a number disables Save', (
    tester,
  ) async {
    await _pump(tester);

    for (final bad in ['0', '121', 'abc', '3.5']) {
      await tester.enterText(_field('Age'), bad);
      await tester.pump();
      expect(
        find.text('Enter an age from 1 to 120.'),
        findsOneWidget,
        reason: bad,
      );
      expect(_saveEnabled(tester), isFalse, reason: bad);
    }

    for (final good in ['1', '120']) {
      await tester.enterText(_field('Age'), good);
      await tester.pump();
      expect(_saveEnabled(tester), isTrue, reason: good);
    }
  });

  testWidgets('a stored age that fails the rule loads and blocks Save', (
    tester,
  ) async {
    await _pump(
      tester,
      load: () async => const EditProfileData(name: 'A', age: '500'),
    );

    expect(find.text('500'), findsOneWidget);
    expect(find.text('Enter an age from 1 to 120.'), findsOneWidget);
    expect(_saveEnabled(tester), isFalse);
  });

  testWidgets('shows a spinner and ignores taps while saving', (tester) async {
    final gate = Completer<void>();
    var calls = 0;
    await _pump(
      tester,
      save: (_) {
        calls++;
        return gate.future;
      },
    );

    await _tapSave(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Save Changes'), findsNothing);
    expect(_saveEnabled(tester), isFalse);

    await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
    await tester.pump();
    expect(calls, 1);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(EditProfilePage), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a save error shows the message and re-enables Save', (
    tester,
  ) async {
    await _pump(tester, save: (_) async => throw StateError('boom'));

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('Could not save your changes. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('boom'), findsNothing);
    // ELE-107: a floating notice, not red text under the button.
    expect(
      find.descendant(
        of: find.byKey(const Key('app-notice-error')),
        matching: find.text('Could not save your changes. Please try again.'),
      ),
      findsOneWidget,
    );
    expect(_saveEnabled(tester), isTrue);
  });

  testWidgets('a failed-save notice does not outlive the page', (tester) async {
    await _pump(tester, save: (_) async => throw StateError('boom'));

    await _tapSave(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('app-notice-error')), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(EditProfilePage), findsNothing);
    expect(find.byKey(const Key('app-notice-error')), findsNothing);
  });

  testWidgets('a not-signed-in save shows its own message', (tester) async {
    await _pump(
      tester,
      save: (_) async =>
          throw const EditProfileException('You are not signed in.'),
    );

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(find.text('You are not signed in.'), findsOneWidget);
  });

  testWidgets('shows skeletons while loading', (tester) async {
    final gate = Completer<EditProfileData>();
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: fakeServicesBuilder,
        home: EditProfilePage(loadProfile: () => gate.future),
      ),
    );
    await tester.pump();

    expect(find.byType(TextField), findsNothing);
    expect(find.bySemanticsLabel('Loading profile'), findsOneWidget);

    gate.complete(_loaded);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(4));
  });

  testWidgets('a load error shows Retry and keeps the fields editable', (
    tester,
  ) async {
    var attempts = 0;
    await _pump(
      tester,
      load: () async {
        attempts++;
        return attempts == 1
            ? const EditProfileData(name: 'From auth', loadFailed: true)
            : _loaded;
      },
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('app-notice-error')),
        matching: find.text('Could not load your saved details.'),
      ),
      findsOneWidget,
    );
    expect(find.text('From auth'), findsOneWidget);

    await tester.enterText(_field('Age'), '40');
    await tester.pump();

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Could not load your saved details.'), findsNothing);
    // Retry fills empty fields and keeps what the user typed.
    expect(find.text('From auth'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);
    expect(find.text('742 Evergreen Terrace'), findsOneWidget);
  });

  testWidgets('a loader that throws is treated as a load error', (
    tester,
  ) async {
    await _pump(tester, load: () async => throw StateError('offline'));

    expect(find.text('Could not load your saved details.'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(4));
  });

  testWidgets('Cancel pops the page', (tester) async {
    await _pump(tester);
    expect(find.byType(EditProfilePage), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfilePage), findsNothing);
  });
}
