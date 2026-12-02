import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/profile/presentation/profile_avatar.dart';
import 'package:zmen_mobile/features/profile/presentation/profile_summary.dart';

import 'helpers/fake_app_services.dart';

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

  @override
  User? get currentUser => _user;
}

Future<void> _pumpWidget(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: home,
    ),
  );
  await tester.pump();
}

/// Records the summary the builder hands out.
Future<ProfileSummary> _summaryFor(
  WidgetTester tester, {
  User? user,
  String? fallback,
  String? stored,
}) async {
  late ProfileSummary seen;
  await tester.pumpWidget(
    MaterialApp(
      home: ProfileSummaryBuilder(
        auth: _FakeAuth(user),
        fallbackName: fallback,
        nameStream: Stream.value(stored).asBroadcastStream(),
        builder: (context, s) {
          seen = s;
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pump();
  return seen;
}

void main() {
  group('ELE-111 QA: fallback chain', () {
    testWidgets('stored name wins over fallback and signed-in name', (
      tester,
    ) async {
      final s = await _summaryFor(
        tester,
        user: _FakeUser(displayName: 'Auth', email: 'a@x.test'),
        fallback: 'Fallback',
        stored: 'Stored',
      );
      expect(s.name, 'Stored');
      expect(s.title, 'Stored');
      expect(s.initials, 'S');
    });

    testWidgets('blank stored name falls to fallbackName', (tester) async {
      final s = await _summaryFor(
        tester,
        user: _FakeUser(displayName: 'Auth', email: 'a@x.test'),
        fallback: 'Fallback',
        stored: '   ',
      );
      expect(s.name, 'Fallback');
    });

    testWidgets('no stored or fallback name uses the signed-in name', (
      tester,
    ) async {
      final s = await _summaryFor(
        tester,
        user: _FakeUser(displayName: 'Auth Person', email: 'a@x.test'),
      );
      expect(s.name, 'Auth Person');
      expect(s.initials, 'AP');
    });

    testWidgets('no name at all uses the email as title and initial', (
      tester,
    ) async {
      final s = await _summaryFor(
        tester,
        user: _FakeUser(displayName: '', email: 'zed@x.test'),
      );
      expect(s.name, isNull);
      expect(s.title, 'zed@x.test');
      expect(s.initials, 'Z');
    });

    testWidgets('nothing at all gives no title and no initials', (
      tester,
    ) async {
      final s = await _summaryFor(tester);
      expect(s.title, isNull);
      expect(s.initials, isNull);
    });
  });

  group('ELE-111 QA: Home and Settings agree', () {
    for (final screen in ['Home', 'Settings']) {
      testWidgets('$screen shows a stored name and follows a rename', (
        tester,
      ) async {
        final c = StreamController<String?>.broadcast();
        addTearDown(c.close);
        await _pumpWidget(
          tester,
          screen == 'Home'
              ? HomePage(
                  historyStream: () => Stream.value(const []),
                  fillMetrics: (e) async => e,
                  profileNameStream: c.stream,
                )
              : AccountSettingsPage(
                  auth: _FakeAuth(_FakeUser(email: 'm@x.test')),
                  profileNameStream: c.stream,
                ),
        );
        c.add('Marcus Vance');
        await tester.pump();
        await tester.pump();
        expect(find.text('Marcus Vance'), findsOneWidget);
        expect(find.text('MV'), findsOneWidget);

        c.add('Zoe Park');
        await tester.pump();
        await tester.pump();
        expect(find.text('Zoe Park'), findsOneWidget);
        expect(find.text('ZP'), findsOneWidget);
        expect(find.text('Marcus Vance'), findsNothing);
      });
    }

    testWidgets('Home with no name anywhere shows User and a person icon', (
      tester,
    ) async {
      await _pumpWidget(
        tester,
        HomePage(
          historyStream: () => Stream.value(const []),
          fillMetrics: (e) async => e,
          profileNameStream: Stream<String?>.value(null).asBroadcastStream(),
        ),
      );
      expect(find.text('User'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ProfileAvatar),
          matching: find.byIcon(Icons.person_outline),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Settings shows the email as main line when no name', (
      tester,
    ) async {
      await _pumpWidget(
        tester,
        AccountSettingsPage(
          auth: _FakeAuth(_FakeUser(email: 'zed@x.test')),
          profileNameStream: Stream<String?>.value(null).asBroadcastStream(),
        ),
      );
      expect(find.text('zed@x.test'), findsOneWidget);
      expect(find.text('Z'), findsOneWidget);
    });

    testWidgets('both screens use the one ProfileAvatar widget', (
      tester,
    ) async {
      await _pumpWidget(
        tester,
        HomePage(
          historyStream: () => Stream.value(const []),
          fillMetrics: (e) async => e,
          userName: 'Ada Lovelace',
          profileNameStream: Stream<String?>.value(null).asBroadcastStream(),
        ),
      );
      expect(find.byType(ProfileAvatar), findsOneWidget);
      expect(tester.getSize(find.byType(ProfileAvatar)), const Size(48, 48));
      await _pumpWidget(
        tester,
        AccountSettingsPage(
          auth: _FakeAuth(_FakeUser(displayName: 'Ada Lovelace')),
          profileNameStream: Stream<String?>.value(null).asBroadcastStream(),
        ),
      );
      expect(find.byType(ProfileAvatar), findsOneWidget);
      expect(tester.getSize(find.byType(ProfileAvatar)), const Size(60, 60));
      expect(find.text('AL'), findsOneWidget);
    });
  });
}
