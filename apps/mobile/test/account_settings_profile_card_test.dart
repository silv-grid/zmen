import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

void main() {
  group('profileInitials', () {
    test('two words give two letters', () {
      expect(profileInitials('Marcus Vance', 'a@b.c'), 'MV');
    });
    test('one word gives one letter, upper-cased', () {
      expect(profileInitials('marcus', 'a@b.c'), 'M');
    });
    test('extra words and spaces are ignored', () {
      expect(profileInitials('  ana  maria lopez ', null), 'AM');
    });
    test('no username falls back to the email letter', () {
      expect(profileInitials(null, 'zed@b.c'), 'Z');
      expect(profileInitials('  ', 'zed@b.c'), 'Z');
    });
    test('accented and lower-case names are upper-cased', () {
      expect(profileInitials('élodie', null), 'É');
      expect(profileInitials('ada lovelace', null), 'AL');
    });
    test('an emoji first character is kept whole, not split', () {
      expect(profileInitials('😀 Smile', null), '😀S');
      expect(profileInitials(null, '😀@x.test'), '😀');
    });
    test('nothing gives null', () {
      expect(profileInitials(null, null), isNull);
      expect(profileInitials('', ''), isNull);
    });
  });

  group('ProfileCardContent', () {
    testWidgets('shows the name, email and initials, never "Username"', (
      t,
    ) async {
      await t.pumpWidget(
        _wrap(
          ProfileCardContent(
            name: 'Marcus Vance',
            email: 'marcus@example.com',
            onEdit: () {},
          ),
        ),
      );
      expect(find.text('Marcus Vance'), findsOneWidget);
      expect(find.text('marcus@example.com'), findsOneWidget);
      expect(find.text('MV'), findsOneWidget);
      expect(find.text('Username'), findsNothing);
      expect(find.text('Edit Profile'), findsOneWidget);
    });

    testWidgets('without a username the email is the main line', (t) async {
      await t.pumpWidget(
        _wrap(
          ProfileCardContent(
            name: null,
            email: 'zed@example.com',
            onEdit: () {},
          ),
        ),
      );
      expect(find.text('zed@example.com'), findsOneWidget);
      expect(find.text('Z'), findsOneWidget);
      expect(find.text('Username'), findsNothing);
    });

    testWidgets('no name and no email shows a person icon', (t) async {
      await t.pumpWidget(
        _wrap(ProfileCardContent(name: null, email: null, onEdit: () {})),
      );
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      expect(find.text('Username'), findsNothing);
    });

    testWidgets('card height is the same with and without data', (t) async {
      await t.pumpWidget(
        _wrap(ProfileCardContent(name: 'A B', email: 'a@b.c', onEdit: () {})),
      );
      final full = t.getSize(find.byType(ProfileCardContent)).height;
      await t.pumpWidget(
        _wrap(ProfileCardContent(name: null, email: null, onEdit: () {})),
      );
      expect(t.getSize(find.byType(ProfileCardContent)).height, full);
    });
  });
}
