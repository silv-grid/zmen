import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';

import 'helpers/fake_app_services.dart';

/// Stands in for the `users/{uid}` Firestore document: Home and Settings listen
/// to it, and a save in Edit Profile writes to it.
class _FakeProfile {
  final _controller = StreamController<String?>.broadcast();

  Stream<String?> get names => _controller.stream;

  void write(String? name) => _controller.add(name);

  void close() => _controller.close();
}

Future<void> _pump(
  WidgetTester tester,
  _FakeProfile profile,
  Widget home,
) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(profile.close);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: home,
    ),
  );
  await tester.pump();
}

/// Opens Edit Profile above [home], saves [name], and returns to [home].
Future<void> _saveNameInEditProfile(
  WidgetTester tester,
  _FakeProfile profile,
  String name,
) async {
  Navigator.of(tester.element(find.byType(Scaffold).first)).push(
    MaterialPageRoute<void>(
      builder: (_) => EditProfilePage(
        loadProfile: () async => const EditProfileData(name: 'Old Name'),
        saveProfile: (data) async => profile.write(data.name),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextField, 'Old Name'), name);
  await tester.pump();
  await tester.tap(find.text('Save Changes'));
  await tester.pumpAndSettle();
}

void main() {
  group('ELE-111 Home and Settings read the same profile', () {
    testWidgets('a name saved in Edit Profile shows on Home', (tester) async {
      final profile = _FakeProfile();
      await _pump(
        tester,
        profile,
        HomePage(
          historyStream: () => Stream.value(const []),
          fillMetrics: (e) async => e,
          userName: 'Old Name',
          profileNameStream: profile.names,
        ),
      );
      expect(find.text('Old Name'), findsOneWidget);

      await _saveNameInEditProfile(tester, profile, 'Marcus Vance');

      expect(find.text('Marcus Vance'), findsOneWidget);
      expect(find.text('Old Name'), findsNothing);
      expect(find.text('MV'), findsOneWidget);
    });

    testWidgets('a name saved in Edit Profile shows on Settings', (
      tester,
    ) async {
      final profile = _FakeProfile();
      await _pump(
        tester,
        profile,
        AccountSettingsPage(profileNameStream: profile.names),
      );

      await _saveNameInEditProfile(tester, profile, 'Marcus Vance');

      expect(find.text('Marcus Vance'), findsOneWidget);
      expect(find.text('MV'), findsOneWidget);
    });

    testWidgets('Home shows the initials of a multi-word profile name', (
      tester,
    ) async {
      final profile = _FakeProfile();
      final home = HomePage(
        historyStream: () => Stream.value(const []),
        fillMetrics: (e) async => e,
        profileNameStream: profile.names,
      );
      await _pump(tester, profile, home);
      profile.write('ana maria lopez');
      await tester.pump();
      expect(find.text('ana maria lopez'), findsOneWidget);
      expect(find.text('AM'), findsOneWidget);
    });

    testWidgets('a blank profile name falls back to the signed-in name', (
      tester,
    ) async {
      final profile = _FakeProfile();
      await _pump(
        tester,
        profile,
        HomePage(
          historyStream: () => Stream.value(const []),
          fillMetrics: (e) async => e,
          userName: 'Auth Name',
          profileNameStream: profile.names,
        ),
      );
      profile.write('  ');
      await tester.pump();
      expect(find.text('Auth Name'), findsOneWidget);
    });
  });
}
