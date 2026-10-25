import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/user_profile.dart';
import 'package:zmen_mobile/data/repositories/fake_profile_repository.dart';
import 'package:zmen_mobile/data/repositories/profile_repository.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/profile/presentation/avatar_characters.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';
import 'package:zmen_mobile/features/profile/presentation/profile_avatar.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/text_lines.dart';

const _uid = 'u1';

/// Records every save with all its arguments.
class _Repo implements ProfileRepository {
  _Repo({this.failSaves = 0});

  final inner = FakeProfileRepository();
  int failSaves;
  final calls = <Map<String, String?>>[];

  @override
  Stream<UserProfile?> watch(String uid) => inner.watch(uid);

  @override
  Future<UserProfile?> load(String uid) => inner.load(uid);

  @override
  Future<void> save(
    String uid, {
    required String displayName,
    required String age,
    required String address,
    required String? avatarId,
  }) async {
    calls.add({
      'name': displayName,
      'age': age,
      'address': address,
      'avatarId': avatarId,
    });
    if (failSaves > 0) {
      failSaves--;
      throw StateError('offline');
    }
    await inner.save(
      uid,
      displayName: displayName,
      age: age,
      address: address,
      avatarId: avatarId,
    );
  }
}

_Repo _seeded({String? avatarId, int failSaves = 0}) {
  final repo = _Repo(failSaves: failSaves);
  repo.inner.seed(
    _uid,
    UserProfile(
      displayName: 'Marcus Vance',
      age: '35',
      address: '1 Main St',
      avatarId: avatarId,
    ),
  );
  return repo;
}

void _view(WidgetTester tester, Size size, double scale) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Widget _app(Widget home) => MaterialApp(
  theme: AppTheme.light,
  builder: fakeServicesBuilder,
  home: home,
);

Future<void> _pumpEdit(
  WidgetTester tester,
  ProfileRepository repo, {
  Size size = const Size(393, 1200),
  double scale = 1.0,
}) async {
  _view(tester, size, scale);
  await tester.pumpWidget(
    _app(EditProfilePage(profileRepository: repo, uid: _uid)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBundledFonts);

  group('ELE-117: catalogue', () {
    test('ELE-117: 12 characters, ids char-01..12, names match icons', () {
      const expected = [
        ('Paw', Icons.pets),
        ('Bunny', Icons.cruelty_free),
        ('Flower', Icons.local_florist),
        ('Cloud', Icons.cloud),
        ('Rocket', Icons.rocket_launch),
        ('Dash', Icons.flutter_dash),
        ('Tree', Icons.park),
        ('Sun', Icons.wb_sunny),
        ('Moon', Icons.bedtime),
        ('Star', Icons.star),
        ('Heart', Icons.favorite),
        ('Leaf', Icons.eco),
      ];
      expect(kAvatarCharacters.length, 12);
      for (var i = 0; i < 12; i++) {
        final c = kAvatarCharacters[i];
        expect(c.id, 'char-${(i + 1).toString().padLeft(2, '0')}');
        expect(c.label, expected[i].$1);
        expect(c.icon, expected[i].$2);
        expect(c.semanticLabel, '${expected[i].$1} avatar');
      }
    });

    test('ELE-117: every character is visually distinct', () {
      final looks = kAvatarCharacters
          .map((c) => (c.icon, c.background, c.foreground))
          .toSet();
      expect(looks.length, 12);
      expect(kAvatarCharacters.map((c) => c.icon).toSet().length, 12);
    });
  });

  group('ELE-117: picker', () {
    testWidgets('ELE-117: 12 named tiles, current one selected, Use initials', (
      tester,
    ) async {
      await _pumpEdit(tester, _seeded(avatarId: 'char-05'));
      await tester.tap(find.text('Choose avatar'));
      await tester.pumpAndSettle();

      for (final c in kAvatarCharacters) {
        expect(find.bySemanticsLabel(c.semanticLabel), findsWidgets);
        expect(find.text(c.label), findsOneWidget);
      }
      final selected = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((s) => s.properties.selected == true)
          .map((s) => s.properties.label)
          .toList();
      expect(selected, ['Rocket avatar']);
      expect(find.text('Use initials'), findsOneWidget);
    });

    testWidgets('ELE-117: dismissing the sheet keeps the selection, no save', (
      tester,
    ) async {
      final repo = _seeded(avatarId: 'char-05');
      await _pumpEdit(tester, repo);
      await tester.tap(find.text('Choose avatar'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(find.text('Use initials'), findsNothing);
      expect(repo.calls, isEmpty);
      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).avatarId,
        'char-05',
      );
    });

    testWidgets('ELE-117: Save makes exactly one call carrying every field', (
      tester,
    ) async {
      final repo = _seeded(avatarId: 'char-05');
      await _pumpEdit(tester, repo);
      await tester.tap(find.text('Choose avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Heart avatar'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty, reason: 'selecting alone must not save');

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(repo.calls, [
        {
          'name': 'Marcus Vance',
          'age': '35',
          'address': '1 Main St',
          'avatarId': 'char-11',
        },
      ]);
    });

    testWidgets('ELE-117: after a failed save the selection stays and a '
        'second Save succeeds', (tester) async {
      final repo = _seeded(failSaves: 1);
      await _pumpEdit(tester, repo);
      await tester.tap(find.text('Choose avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Moon avatar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save your changes. Please try again.'),
        findsOneWidget,
      );
      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).avatarId,
        'char-09',
      );

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(repo.calls.map((c) => c['avatarId']), ['char-09', 'char-09']);
      expect((await repo.load(_uid))?.avatarId, 'char-09');
    });

    testWidgets('ELE-117: a character picked before Retry survives the Retry', (
      tester,
    ) async {
      final repo = _seeded(avatarId: 'char-03');
      var loads = 0;
      _view(tester, const Size(393, 1200), 1.0);
      await tester.pumpWidget(
        _app(
          EditProfilePage(
            profileRepository: repo,
            uid: _uid,
            loadProfile: () async {
              loads++;
              if (loads == 1) throw StateError('offline');
              final p = await repo.load(_uid);
              return EditProfileData(
                name: p!.displayName,
                age: p.age,
                address: p.address,
                avatarId: p.avatarId,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Sun avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).avatarId,
        'char-08',
      );
    });

    testWidgets('ELE-117: Save after a failed load writes nothing, notice '
        'with Retry', (tester) async {
      final repo = _seeded(avatarId: 'char-03');
      _view(tester, const Size(393, 1200), 1.0);
      await tester.pumpWidget(
        _app(
          EditProfilePage(
            profileRepository: repo,
            uid: _uid,
            loadProfile: () async => throw StateError('offline'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Marcus Vance');
      await tester.pump();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(repo.calls, isEmpty);
      expect(find.text('Could not load your saved details.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('ELE-117: loading state shows skeletons, no avatar or button', (
      tester,
    ) async {
      _view(tester, const Size(393, 852), 1.0);
      final gate = Completer<EditProfileData>();
      await tester.pumpWidget(
        _app(EditProfilePage(loadProfile: () => gate.future)),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Loading profile'), findsOneWidget);
      expect(find.text('Choose avatar'), findsNothing);
      gate.complete(const EditProfileData(name: 'Marcus Vance'));
      await tester.pumpAndSettle();
      expect(find.text('Choose avatar'), findsOneWidget);
    });
  });

  group('ELE-117: text rule', () {
    for (final (size, scale) in [
      (const Size(393, 852), 1.0),
      (const Size(393, 852), 1.5),
      (const Size(320, 700), 1.0),
      (const Size(320, 700), 1.5),
    ]) {
      testWidgets('ELE-117: Edit Profile at ${size.width}x${size.height} '
          'x$scale: one line per label, no overflow', (tester) async {
        await _pumpEdit(
          tester,
          _seeded(avatarId: 'char-01'),
          size: size,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        for (final label in ['Choose avatar', 'Save Changes', 'Cancel']) {
          final f = find.text(label);
          expect(f, findsOneWidget);
          await tester.ensureVisible(f);
          final p = tester.renderObject<RenderParagraph>(f);
          expect(lineCount(p), 1, reason: '$label wraps at $size x$scale');
          // Effective size never below the x1.0 size.
          expect(p.textScaler.scale(14), greaterThanOrEqualTo(14));
        }
        await tester.tap(find.text('Choose avatar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final title = find.text('Choose avatar').last;
        expect(lineCount(tester.renderObject<RenderParagraph>(title)), 1);
        expect(
          lineCount(
            tester.renderObject<RenderParagraph>(find.text('Use initials')),
          ),
          1,
        );
      });

      testWidgets('ELE-117: Home header and Settings card at '
          '${size.width}x${size.height} x$scale: no overflow', (tester) async {
        final repo = _Repo();
        repo.inner.seed(
          _uid,
          const UserProfile(
            displayName: 'Bartholomew Montgomery-Featherstonehaugh',
            avatarId: 'char-06',
          ),
        );
        _view(tester, size, scale);
        await tester.pumpWidget(
          _app(
            HomePage(
              historyStream: () => Stream.value(const []),
              fillMetrics: (e) async => e,
              profileStream: repo.watch(_uid),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).avatarId,
          'char-06',
        );

        await tester.pumpWidget(
          _app(AccountSettingsPage(profileStream: repo.watch(_uid))),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.bySemanticsLabel('Dash avatar'), findsOneWidget);
      });
    }
  });

  group('ELE-117: shared avatar on Home and Settings', () {
    testWidgets('ELE-117: Home and Settings show the same character and name '
        '(ELE-111)', (tester) async {
      final repo = _seeded(avatarId: 'char-10');
      _view(tester, const Size(393, 1500), 1.0);
      await tester.pumpWidget(
        _app(
          HomePage(
            historyStream: () => Stream.value(const []),
            fillMetrics: (e) async => e,
            profileStream: repo.watch(_uid),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).avatarId,
        'char-10',
      );
      expect(find.textContaining('Marcus'), findsWidgets);

      await tester.pumpWidget(
        _app(AccountSettingsPage(profileStream: repo.watch(_uid))),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Star avatar'), findsOneWidget);
      expect(find.textContaining('Marcus'), findsWidgets);
    });

    testWidgets('ELE-117: unknown id on Home and Settings falls back to '
        'initials', (tester) async {
      final repo = _Repo();
      repo.inner.seed(
        _uid,
        UserProfile.fromMap({'displayName': 'Marcus Vance', 'avatarId': 'zz'}),
      );
      _view(tester, const Size(393, 1500), 1.0);
      await tester.pumpWidget(
        _app(
          HomePage(
            historyStream: () => Stream.value(const []),
            fillMetrics: (e) async => e,
            profileStream: repo.watch(_uid),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('MV'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ELE-117: existing name-only injection points still work, '
        'initials shown', (tester) async {
      _view(tester, const Size(393, 1500), 1.0);
      final names = StreamController<String?>.broadcast();
      addTearDown(names.close);
      await tester.pumpWidget(
        _app(
          HomePage(
            historyStream: () => Stream.value(const []),
            fillMetrics: (e) async => e,
            profileNameStream: names.stream,
          ),
        ),
      );
      await tester.pumpAndSettle();
      names.add('Ada Lovelace');
      await tester.pumpAndSettle();
      expect(find.text('AL'), findsOneWidget);

      final settingsNames = StreamController<String?>.broadcast();
      addTearDown(settingsNames.close);
      await tester.pumpWidget(
        _app(AccountSettingsPage(profileNameStream: settingsNames.stream)),
      );
      await tester.pumpAndSettle();
      settingsNames.add('Ada Lovelace');
      await tester.pumpAndSettle();
      expect(find.text('AL'), findsOneWidget);
    });

    test('ELE-117: avatar contrast stays at or above 4.5:1', () {
      double lum(Color c) {
        double ch(double v) => v <= 0.03928
            ? v / 12.92
            : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
        return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
      }

      for (final c in kAvatarCharacters) {
        final a = lum(c.foreground);
        final b = lum(c.background);
        final ratio = ((a > b ? a : b) + 0.05) / ((a > b ? b : a) + 0.05);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: c.label);
      }
    });
  });
}
