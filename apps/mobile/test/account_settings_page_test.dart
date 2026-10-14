import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'helpers/fake_app_services.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/help/presentation/help_page.dart';
import 'package:zmen_mobile/features/legal/presentation/privacy_terms_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';

AuthRepository _signedIn() =>
    _FakeAuth(_FakeUser(displayName: 'Ada Lovelace', email: 'a@x.test'));

Future<void> _pump(WidgetTester tester, {bool asPushedRoute = false}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  Widget home = AccountSettingsPage(auth: _signedIn());
  if (asPushedRoute) {
    home = Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => AccountSettingsPage(auth: _signedIn())),
          ),
          child: const Text('open'),
        ),
      ),
    );
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: home,
    ),
  );
  if (asPushedRoute) {
    await tester.tap(find.text('open'));
  }
  await tester.pumpAndSettle();
}

/// [settle] is false for pages that start network or platform work on mount
/// (FindHospitalPage) and so never settle in a test.
Future<void> _tapRow(
  WidgetTester tester,
  String title, {
  bool settle = true,
}) async {
  final row = find.widgetWithText(SettingsRow, title);
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }
}

class _FakeUser implements User {
  _FakeUser({this.displayName, this.email});

  @override
  final String? displayName;

  @override
  final String? email;

  @override
  String get uid => 'uid-1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth extends AuthRepository {
  _FakeAuth(this._user);

  final User? _user;
  int signOuts = 0;

  @override
  User? get currentUser => _user;

  @override
  Future<void> signOut() async => signOuts++;
}

Future<void> _pumpWithAuth(WidgetTester tester, AuthRepository auth) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: AccountSettingsPage(auth: auth),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('AccountSettingsPage signed-in user', () {
    testWidgets('shows the signed-in name and email', (tester) async {
      await _pumpWithAuth(
        tester,
        _FakeAuth(_FakeUser(displayName: 'Ada Lovelace', email: 'a@x.test')),
      );

      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('a@x.test'), findsOneWidget);
    });

    testWidgets('without a username the email is the main line, once', (
      tester,
    ) async {
      await _pumpWithAuth(tester, _FakeAuth(_FakeUser(email: 'a@x.test')));

      expect(find.text('a@x.test'), findsOneWidget);
      expect(find.text('Username'), findsNothing);
    });

    testWidgets('with neither name nor email there is no placeholder text', (
      tester,
    ) async {
      await _pumpWithAuth(tester, _FakeAuth(_FakeUser()));

      expect(find.text('Username'), findsNothing);
      expect(find.textContaining('@'), findsNothing);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
    });

    testWidgets('with nobody signed in there is no placeholder text', (
      tester,
    ) async {
      await _pumpWithAuth(tester, _FakeAuth(null));

      expect(find.text('Username'), findsNothing);
    });

    testWidgets('Log Out calls signOut on the injected auth', (tester) async {
      final auth = _FakeAuth(_FakeUser(displayName: 'Ada', email: 'a@x.test'));
      await _pumpWithAuth(tester, auth);

      final button = find.widgetWithText(DangerTonalButton, 'Log Out');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(auth.signOuts, 0);

      await tester.tap(button);
      await tester.pump();

      expect(auth.signOuts, 1);
    });
  });

  group('AccountSettingsPage', () {
    testWidgets('shows the profile card with the Edit Profile action', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('Edit Profile'), findsOneWidget);
    });

    testWidgets('Edit Profile sits on its own row below the name, right', (
      tester,
    ) async {
      await _pump(tester);

      final name = tester.getRect(find.text('Ada Lovelace'));
      final edit = tester.getRect(find.text('Edit Profile'));
      expect(edit.top, greaterThan(name.bottom));
      expect(edit.center.dx, greaterThan(393 / 2));
      final card = tester.getRect(
        find.ancestor(
          of: find.text('Ada Lovelace'),
          matching: find.byType(AppCard),
        ),
      );
      expect(card.right - edit.right, lessThan(70));
    });

    testWidgets('the name uses the 18 pt title token', (tester) async {
      await _pump(tester);

      final style = tester.widget<Text>(find.text('Ada Lovelace')).style!;
      expect(style.fontSize, AppTypography.titleSmall.fontSize);
    });

    testWidgets('cards use the softer per-screen shadow, not the default', (
      tester,
    ) async {
      await _pump(tester);

      final cards = tester.widgetList<AppCard>(find.byType(AppCard));
      expect(cards, isNotEmpty);
      for (final card in cards) {
        expect(card.shadows, isNotNull);
        final alpha = card.shadows!.single.color.a;
        expect(alpha, lessThan(AppShadows.card.single.color.a));
      }
    });

    testWidgets('Privacy & Terms uses the same icon tone as Call a Doctor', (
      tester,
    ) async {
      await _pump(tester);

      IconCircleTone toneOf(String title) => tester
          .widget<IconCircle>(
            find.descendant(
              of: find.widgetWithText(SettingsRow, title),
              matching: find.byType(IconCircle),
            ),
          )
          .tone;
      await tester.ensureVisible(find.text('Privacy & Terms'));
      expect(toneOf('Privacy & Terms'), toneOf('Call a Doctor'));
    });

    testWidgets('groups the rows into the three sections', (tester) async {
      await _pump(tester);

      for (final header in [
        'CARE & SERVICES',
        'RESOURCES & SUPPORT',
        'LEGAL & SECURITY',
      ]) {
        expect(find.text(header), findsOneWidget, reason: header);
      }
      for (final title in [
        'Call a Doctor',
        'Find a Hospital & Clinics',
        'Help & Guides',
        'Testing Kit Instructions',
        'Privacy & Terms',
      ]) {
        expect(
          find.widgetWithText(SettingsRow, title),
          findsOneWidget,
          reason: title,
        );
      }
    });

    testWidgets('leaves out what has no data behind it (D5, D6)', (
      tester,
    ) async {
      await _pump(tester);

      for (final text in [
        'Verified Patient',
        'APP SETTINGS',
        'App Settings',
        'Notifications',
        'System Theme',
        'Only you and your doctor can see your information',
      ]) {
        expect(find.text(text), findsNothing, reason: text);
      }
      expect(find.textContaining('Patient ID'), findsNothing);
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(Image), findsNothing);
      expect(find.byType(CircleAvatar), findsNothing);
    });

    testWidgets('never claims what the app does not do (D4, D9)', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.textContaining('telehealth'), findsNothing);
      expect(find.textContaining('encrypted'), findsNothing);
      expect(find.textContaining('video'), findsNothing);
      expect(find.textContaining('Partnered'), findsNothing);
    });

    testWidgets('Log Out is a danger tonal button and is enabled', (
      tester,
    ) async {
      await _pump(tester);

      final button = find.widgetWithText(DangerTonalButton, 'Log Out');
      await tester.ensureVisible(button);
      expect(button, findsOneWidget);
      expect(tester.widget<DangerTonalButton>(button).onPressed, isNotNull);
    });

    group('navigation', () {
      testWidgets('Edit Profile opens EditProfilePage', (tester) async {
        await _pump(tester);
        await tester.tap(find.text('Edit Profile'));
        await tester.pumpAndSettle();
        expect(find.byType(EditProfilePage), findsOneWidget);
      });

      testWidgets('Call a Doctor opens CallDoctorPage', (tester) async {
        await _pump(tester);
        await _tapRow(tester, 'Call a Doctor');
        expect(find.byType(CallDoctorPage), findsOneWidget);
        expect(
          tester
              .widget<CallDoctorPage>(find.byType(CallDoctorPage))
              .screeningContext,
          isNull,
        );
      });

      testWidgets('Find a Hospital & Clinics opens FindHospitalPage', (
        tester,
      ) async {
        await _pump(tester);
        await _tapRow(tester, 'Find a Hospital & Clinics', settle: false);
        expect(find.byType(FindHospitalPage), findsOneWidget);
        expect(
          tester
              .widget<FindHospitalPage>(find.byType(FindHospitalPage))
              .screeningContext,
          isNull,
        );
      });

      testWidgets('Help & Guides opens HelpPage', (tester) async {
        await _pump(tester);
        await _tapRow(tester, 'Help & Guides');
        expect(find.byType(HelpPage), findsOneWidget);
      });

      testWidgets('Testing Kit Instructions opens HelpPage', (tester) async {
        await _pump(tester);
        await _tapRow(tester, 'Testing Kit Instructions');
        expect(find.byType(HelpPage), findsOneWidget);
      });

      testWidgets('Privacy & Terms opens PrivacyTermsPage', (tester) async {
        await _pump(tester);
        await _tapRow(tester, 'Privacy & Terms');
        expect(find.byType(PrivacyTermsPage), findsOneWidget);
      });

      testWidgets('has no separate Terms of Service row (ELE-38)', (
        tester,
      ) async {
        await _pump(tester);
        expect(find.text('Terms of Service'), findsNothing);
      });
    });

    group('back arrow', () {
      testWidgets('is hidden at a tab root, where nothing can pop', (
        tester,
      ) async {
        await _pump(tester);
        expect(find.byIcon(Icons.arrow_back), findsNothing);
      });

      testWidgets('is shown when the page was pushed', (tester) async {
        await _pump(tester, asPushedRoute: true);
        expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      });
    });

    testWidgets('fits a 320 wide phone at text scale 1.3 without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: AccountSettingsPage(auth: _signedIn()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
