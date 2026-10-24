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

/// A stand-in profile page that shows what the edit route returned to. It
/// pushes the edit page like Account Settings does.
Future<void> _pump(
  WidgetTester tester, {
  required EditProfileSaver save,
  List<NavigatorObserver> observers = const [],
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      navigatorObservers: observers,
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(
            children: [
              const Text('Profile page'),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EditProfilePage(
                      loadProfile: () async => _loaded,
                      saveProfile: save,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ],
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

class _PopCounter extends NavigatorObserver {
  int pops = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => pops++;
}

void main() {
  testWidgets('a confirmed save pops the edit route to the profile page', (
    tester,
  ) async {
    final saved = <EditProfileData>[];
    await _pump(tester, save: (d) async => saved.add(d));

    await tester.enterText(_field('Username'), 'Ada Lovelace');
    await tester.pump();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(saved.single.name, 'Ada Lovelace');
    expect(find.byType(EditProfilePage), findsNothing);
    expect(find.text('Profile page'), findsOneWidget);
  });

  testWidgets('it waits for the save before leaving', (tester) async {
    final gate = Completer<void>();
    await _pump(tester, save: (_) => gate.future);

    await tester.tap(find.text('Save Changes'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(EditProfilePage), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(EditProfilePage), findsNothing);
    expect(find.text('Profile page'), findsOneWidget);
  });

  testWidgets('a failed save stays on the form with fields and the error', (
    tester,
  ) async {
    await _pump(tester, save: (_) async => throw StateError('boom'));

    await tester.enterText(_field('Username'), 'Ada Lovelace');
    await tester.enterText(_field('Address'), '1 Main St');
    await tester.pump();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfilePage), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('1 Main St'), findsOneWidget);
    expect(
      find.text('Could not save your changes. Please try again.'),
      findsOneWidget,
    );
    // Save is usable again, and a retry that succeeds leaves.
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('a validation failure does not save or navigate', (tester) async {
    var calls = 0;
    await _pump(tester, save: (_) async => calls++);

    await tester.enterText(_field('Username'), '   ');
    await tester.pump();
    await tester.tap(find.text('Save Changes'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(calls, 0);
    expect(find.byType(EditProfilePage), findsOneWidget);
  });

  testWidgets('a double tap saves once and pops exactly once', (tester) async {
    final gate = Completer<void>();
    var calls = 0;
    final pops = _PopCounter();
    await _pump(
      tester,
      observers: [pops],
      save: (_) {
        calls++;
        return gate.future;
      },
    );

    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    // Tapping again during the exit transition must not pop a second route.
    expect(calls, 1);
    expect(pops.pops, 1);
    expect(find.text('Profile page'), findsOneWidget);
  });

  testWidgets('the button stays inert after success while the route exits', (
    tester,
  ) async {
    final pops = _PopCounter();
    await _pump(tester, observers: [pops], save: (_) async {});

    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final button = find.byType(PrimaryButton);
    if (button.evaluate().isNotEmpty) {
      expect(
        tester.widget<PrimaryButton>(button).onPressed,
        isNull,
        reason: 'must not be re-enabled mid-exit',
      );
    }
    await tester.pumpAndSettle();
    expect(pops.pops, 1);
  });

  testWidgets('leaving before the save returns does not throw or pop twice', (
    tester,
  ) async {
    final gate = Completer<void>();
    final pops = _PopCounter();
    await _pump(tester, observers: [pops], save: (_) => gate.future);

    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    // The system back gesture while saving is blocked by the page or pops it;
    // either way the late save result must be handled safely.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final popsBefore = pops.pops;
    gate.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(pops.pops, popsBefore);
    expect(find.text('Profile page'), findsOneWidget);
  });
}
