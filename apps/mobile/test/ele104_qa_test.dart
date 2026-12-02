import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';

import 'helpers/fake_app_services.dart';

/// ELE-104 QA: Save Changes awaits the save, then pops exactly the edit route.
const _loaded = EditProfileData(
  name: 'Marcus Vance',
  age: '35',
  address: '742 Evergreen Terrace',
  email: 'marcus@example.com',
);

class _Observer extends NavigatorObserver {
  final popped = <String?>[];
  final removed = <String?>[];

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      popped.add(route.settings.name);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      removed.add(route.settings.name);
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppInputField && w.label == label),
  matching: find.byType(TextField),
);

PrimaryButton _save(WidgetTester tester) =>
    tester.widget<PrimaryButton>(find.byType(PrimaryButton));

/// A profile page that opens the edit page like Account Settings does, inside
/// a nested navigator (the tab navigator of MainShell) under a root route.
Future<_Observer> _pump(
  WidgetTester tester, {
  required EditProfileSaver save,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final nested = _Observer();
  final root = _Observer();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      navigatorObservers: [root],
      home: Scaffold(
        body: Navigator(
          observers: [nested],
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'profile'),
            builder: (context) => Column(
              children: [
                const Text('Profile page'),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: 'edit'),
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
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return nested;
}

void main() {
  testWidgets('success pops only the edit route of its own navigator', (
    tester,
  ) async {
    final saved = <EditProfileData>[];
    final nested = await _pump(tester, save: (d) async => saved.add(d));
    await tester.enterText(_field('Username'), '  Ada Lovelace  ');
    await tester.enterText(_field('Age'), ' 36 ');
    await tester.pump();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(saved.single.name, 'Ada Lovelace');
    expect(saved.single.age, '36');
    expect(nested.popped, ['edit']);
    expect(find.text('Profile page'), findsOneWidget);
    expect(find.byType(EditProfilePage), findsNothing);
  });

  testWidgets('while saving: button loading, fields and Cancel disabled', (
    tester,
  ) async {
    final gate = Completer<void>();
    await _pump(tester, save: (_) => gate.future);
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    expect(_save(tester).loading, isTrue);
    expect(_save(tester).onPressed, isNull);
    expect(tester.widget<TextField>(_field('Username')).enabled, isFalse);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    gate.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('two taps before a frame save once and pop once', (tester) async {
    final gate = Completer<void>();
    var calls = 0;
    final nested = await _pump(
      tester,
      save: (_) {
        calls++;
        return gate.future;
      },
    );
    // No pump between the taps: the button is not yet rebuilt as disabled.
    final onPressed = _save(tester).onPressed!;
    onPressed();
    onPressed();
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(nested.popped, ['edit']);
    expect(find.text('Profile page'), findsOneWidget);
  });

  testWidgets('an EditProfileException keeps the form and shows its message', (
    tester,
  ) async {
    var calls = 0;
    final nested = await _pump(
      tester,
      save: (_) async {
        calls++;
        if (calls == 1) throw const EditProfileException('Sign in again.');
      },
    );
    await tester.enterText(_field('Username'), 'Ada');
    await tester.pump();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in again.'), findsOneWidget);
    expect(find.byType(EditProfilePage), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
    expect(nested.popped, isEmpty);
    expect(_save(tester).onPressed, isNotNull);
    // ELE-107: the message is a notice, not field text, so editing leaves it
    // up; the next save clears it, succeeds and pops exactly once.
    await tester.enterText(_field('Username'), 'Ada L');
    await tester.pump();
    expect(find.text('Sign in again.'), findsOneWidget);
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in again.'), findsNothing);
    expect(calls, 2);
    expect(nested.popped, ['edit']);
    expect(find.text('Profile page'), findsOneWidget);
  });

  testWidgets('an invalid age neither saves nor navigates', (tester) async {
    var calls = 0;
    final nested = await _pump(tester, save: (_) async => calls++);
    await tester.enterText(_field('Age'), '200');
    await tester.pump();
    expect(find.text('Enter an age from 1 to 120.'), findsOneWidget);
    expect(_save(tester).onPressed, isNull);
    await tester.tap(find.text('Save Changes'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(nested.popped, isEmpty);
    expect(find.byType(EditProfilePage), findsOneWidget);
  });

  testWidgets('leaving by system back mid-save, then a late failure, is safe', (
    tester,
  ) async {
    final gate = Completer<void>();
    final nested = await _pump(tester, save: (_) => gate.future);
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    Navigator.of(tester.element(find.byType(EditProfilePage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(EditProfilePage), findsNothing);
    final poppedBefore = nested.popped.length;
    gate.completeError(StateError('late'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(nested.popped.length, poppedBefore);
    expect(find.text('Profile page'), findsOneWidget);
  });

  testWidgets(
    'leaving mid-save, then a late success, does not pop the profile',
    (tester) async {
      final gate = Completer<void>();
      final nested = await _pump(tester, save: (_) => gate.future);
      await tester.tap(find.text('Save Changes'));
      await tester.pump();
      Navigator.of(tester.element(find.byType(EditProfilePage))).pop();
      await tester.pumpAndSettle();
      final poppedBefore = nested.popped.length;
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(nested.popped.length, poppedBefore);
      expect(find.text('Profile page'), findsOneWidget);
    },
  );

  testWidgets('a dialog above the edit page: the edit route is removed, the '
      'dialog stays', (tester) async {
    final gate = Completer<void>();
    final nested = await _pump(tester, save: (_) => gate.future);
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(EditProfilePage)),
        useRootNavigator: false,
        builder: (_) => const AlertDialog(title: Text('Interrupt')),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    gate.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(EditProfilePage), findsNothing);
    expect(find.text('Interrupt'), findsOneWidget);
    expect(nested.removed, ['edit']);
    // The dialog's own pop does not take the profile page with it.
    Navigator.of(tester.element(find.text('Interrupt'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Interrupt'), findsNothing);
    expect(find.text('Profile page'), findsOneWidget);
  });
}
