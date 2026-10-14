import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';


class _User implements User {
  _User({this.displayName, this.email});

  @override
  final String? displayName;

  @override
  final String? email;

  @override
  String get uid => 'uid-91';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends AuthRepository {
  _Auth(this._user);

  final User? _user;

  @override
  User? get currentUser => _user;
}

Future<void> _pumpCard(
  WidgetTester t, {
  String? name,
  String? email,
  double width = 360,
}) async {
  t.view.physicalSize = Size(width, 800);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: ProfileCardContent(name: name, email: email, onEdit: () {}),
        ),
      ),
    ),
  );
}

void main() {
  group('ELE-91 initials edge cases', () {
    test('padded, multi-space name', () {
      expect(profileInitials('  ada   lovelace ', null), 'AL');
    });
    test('accented first letter is upper-cased', () {
      expect(profileInitials('élodie', null), 'É');
    });
    test('digit name and digit email', () {
      expect(profileInitials('7', null), '7');
      expect(profileInitials(null, '9lives@x.test'), '9');
    });
    test('tabs and newlines count as separators', () {
      expect(profileInitials('ada\tlovelace\nking', null), 'AL');
    });
    test('name wins over email even when email is present', () {
      expect(profileInitials('Bo', 'zed@x.test'), 'B');
    });
    test('a single emoji does not throw', () {
      expect(() => profileInitials('😀', null), returnsNormally);
      expect(() => profileInitials('😀 😀', '😀@x.test'), returnsNormally);
    });
  });

  group('ELE-91 initials with multi-unit characters', () {
    test('a flag emoji first does not throw', () {
      expect(() => profileInitials('🇯🇵 Japan', null), returnsNormally);
      expect(() => profileInitials(null, '🇯🇵@x.test'), returnsNormally);
    });
    test('a ZWJ family emoji first does not throw', () {
      expect(
        () => profileInitials('👨‍👩‍👧 Family', 'f@x.test'),
        returnsNormally,
      );
      expect(profileInitials('👨‍👩‍👧', null), isNotEmpty);
    });
    test('a combining-mark name does not throw and keeps the base letter', () {
      // "e" + U+0301 (decomposed), not the precomposed "é".
      final r = profileInitials('élodie', null);
      expect(r, isNotNull);
      expect(r!.startsWith('E'), isTrue);
    });
    testWidgets('a flag emoji name and a ZWJ email render', (t) async {
      await _pumpCard(t, name: '🇯🇵 Japan', email: '👨‍👩‍👧@x.test');
      await t.pump();
      expect(t.takeException(), isNull);
    });
  });

  group('ELE-91 rendering', () {
    testWidgets('an emoji name renders without an exception', (t) async {
      await _pumpCard(t, name: '😀 Smile', email: 'e@x.test');
      await t.pump();
      expect(t.takeException(), isNull);
    });

    testWidgets('an emoji-only email renders without an exception', (t) async {
      await _pumpCard(t, name: null, email: '😀@x.test');
      await t.pump();
      expect(t.takeException(), isNull);
    });

    testWidgets('digit email shows the digit and the email once', (t) async {
      await _pumpCard(t, name: null, email: '1abc@x.test');
      expect(find.text('1'), findsOneWidget);
      expect(find.text('1abc@x.test'), findsOneWidget);
    });

    testWidgets('avatar is a 60 dp circle', (t) async {
      await _pumpCard(t, name: 'Ada Lovelace', email: 'a@x.test');
      final avatar = find.ancestor(
        of: find.text('AL'),
        matching: find.byType(Container),
      );
      final box = t.widget<Container>(avatar.first);
      expect((box.decoration as BoxDecoration).shape, BoxShape.circle);
      expect(t.getSize(avatar.first), const Size(60, 60));
    });

    testWidgets('long name and email stay on one line at 360 dp', (t) async {
      final longName = 'Bartholomew ' * 8;
      final longMail = '${'verylonglocalpart' * 5}@example-domain.test';
      await _pumpCard(t, name: longName.trim(), email: longMail);
      expect(t.takeException(), isNull);
      final nameText = t.widget<Text>(find.text(longName.trim()));
      final mailText = t.widget<Text>(find.text(longMail));
      expect(nameText.maxLines, 1);
      expect(nameText.overflow, TextOverflow.ellipsis);
      expect(mailText.maxLines, 1);
      expect(mailText.overflow, TextOverflow.ellipsis);
      // One line each: height of a single line, not a wrapped block.
      expect(
        t.getSize(find.text(longName.trim())).height,
        lessThan(AppTypography.titleSmall.fontSize! * 2),
      );
      expect(t.getSize(find.text(longMail)).width, lessThan(360));
    });

    testWidgets('a long email as the main line is not repeated', (t) async {
      final longMail = '${'x' * 80}@example.test';
      await _pumpCard(t, name: null, email: longMail);
      expect(find.text(longMail), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('a blank name with an email shows the email once', (t) async {
      await _pumpCard(t, name: '   ', email: 'a@x.test');
      expect(find.text('a@x.test'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('Edit Profile sits bottom-right under the name', (t) async {
      await _pumpCard(t, name: 'Ada Lovelace', email: 'a@x.test');
      final edit = t.getRect(find.text('Edit Profile'));
      final name = t.getRect(find.text('Ada Lovelace'));
      expect(edit.top, greaterThan(name.bottom));
      expect(edit.center.dx, greaterThan(180));
    });

    testWidgets('Edit Profile fires onEdit', (t) async {
      var n = 0;
      t.view.physicalSize = const Size(393, 800);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ProfileCardContent(name: 'A', email: null, onEdit: () => n++),
          ),
        ),
      );
      await t.tap(find.text('Edit Profile'));
      expect(n, 1);
    });
  });

  group('ELE-91 full page', () {
    testWidgets('signed in: no "Username" text anywhere on the page', (
      t,
    ) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AccountSettingsPage(
            auth: _Auth(_User(displayName: 'Ada Lovelace', email: 'a@x.test')),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Username'), findsNothing);
      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('a@x.test'), findsOneWidget);
      expect(find.text('AL'), findsOneWidget);
    });

    testWidgets('signed in without a username: email once, "E" initial', (
      t,
    ) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AccountSettingsPage(auth: _Auth(_User(email: 'eve@x.test'))),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('eve@x.test'), findsOneWidget);
      expect(find.text('E'), findsOneWidget);
      expect(find.text('Username'), findsNothing);
    });

    testWidgets('nobody signed in: person icon, no placeholder text', (
      t,
    ) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AccountSettingsPage(auth: _Auth(null)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      expect(find.text('Username'), findsNothing);
    });
  });
}
