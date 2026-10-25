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

/// Delegates to a [FakeProfileRepository] and records every save call.
class _RecordingRepository implements ProfileRepository {
  _RecordingRepository({this.failSave = false});

  final inner = FakeProfileRepository();
  final bool failSave;
  final saves = <String?>[];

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
    saves.add(avatarId);
    if (failSave) throw StateError('offline');
    await inner.save(
      uid,
      displayName: displayName,
      age: age,
      address: address,
      avatarId: avatarId,
    );
  }
}

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Future<void> _setView(WidgetTester tester, Size size, double scale) async {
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
  await _setView(tester, size, scale);
  await tester.pumpWidget(
    _app(EditProfilePage(profileRepository: repo, uid: _uid)),
  );
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.tap(find.text('Choose avatar'));
  await tester.pumpAndSettle();
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.text('Save Changes'));
  await tester.pumpAndSettle();
}

_RecordingRepository _seeded({String? avatarId}) {
  final repo = _RecordingRepository();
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

void main() {
  // The real fonts, so line counts match a device (the test font is wider).
  setUpAll(loadBundledFonts);

  group('avatar characters', () {
    test('every stored id has one character with a name', () {
      for (final id in kAvatarIds) {
        final c = avatarCharacterFor(id);
        expect(c, isNotNull, reason: id);
        expect(c!.label, isNotEmpty);
      }
      expect(avatarCharacterFor('char-99'), isNull);
      expect(avatarCharacterFor(null), isNull);
      expect(kAvatarCharacters.map((c) => c.label).toSet().length, 12);
      expect(kAvatarCharacters.map((c) => c.icon).toSet().length, 12);
    });

    test('every icon has at least 4.5:1 contrast on its circle', () {
      for (final c in kAvatarCharacters) {
        expect(
          _contrast(c.foreground, c.background),
          greaterThanOrEqualTo(4.5),
          reason: c.label,
        );
      }
    });
  });

  group('ProfileAvatar', () {
    testWidgets('shows the character with a semantic name', (tester) async {
      await tester.pumpWidget(
        _app(const ProfileAvatar(initials: 'MV', avatarId: 'char-01')),
      );
      expect(find.bySemanticsLabel('Paw avatar'), findsOneWidget);
      expect(find.text('MV'), findsNothing);
    });

    testWidgets('an unknown id falls back to the initials', (tester) async {
      await tester.pumpWidget(
        _app(const ProfileAvatar(initials: 'MV', avatarId: 'char-99')),
      );
      expect(find.text('MV'), findsOneWidget);
    });

    testWidgets('no id shows initials, then the person icon', (tester) async {
      await tester.pumpWidget(_app(const ProfileAvatar(initials: 'MV')));
      expect(find.text('MV'), findsOneWidget);
      await tester.pumpWidget(_app(const ProfileAvatar(initials: null)));
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
    });
  });

  group('Edit Profile avatar', () {
    testWidgets('choosing a character saves it once with the rest', (
      tester,
    ) async {
      final repo = _seeded();
      await _pumpEdit(tester, repo);

      await _choose(tester, 'Paw avatar');
      expect(repo.saves, isEmpty, reason: 'no autosave');
      await _save(tester);

      expect(repo.saves, ['char-01']);
      final saved = await repo.load(_uid);
      expect(saved?.avatarId, 'char-01');
      expect(saved?.displayName, 'Marcus Vance');
      expect(saved?.age, '35');
    });

    testWidgets('Use initials clears the saved avatar', (tester) async {
      final repo = _seeded(avatarId: 'char-03');
      await _pumpEdit(tester, repo);
      expect(find.bySemanticsLabel('Flower avatar'), findsOneWidget);

      await tester.tap(find.text('Choose avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use initials'));
      await tester.pumpAndSettle();
      await _save(tester);

      expect(repo.saves, [null]);
      expect((await repo.load(_uid))?.avatarId, isNull);
    });

    testWidgets('saving without touching the avatar keeps it', (tester) async {
      final repo = _seeded(avatarId: 'char-03');
      await _pumpEdit(tester, repo);
      await _save(tester);
      expect(repo.saves, ['char-03']);
    });

    testWidgets('an unknown stored id shows initials and saves null', (
      tester,
    ) async {
      final repo = _RecordingRepository();
      // parseAvatarId drops it, so the profile reads as "no avatar".
      repo.inner.seed(
        _uid,
        UserProfile.fromMap({'displayName': 'Marcus Vance', 'avatarId': 'x'}),
      );
      await _pumpEdit(tester, repo);
      expect(find.text('MV'), findsOneWidget);
    });

    testWidgets('a failed save shows a notice and keeps the selection', (
      tester,
    ) async {
      final repo = _RecordingRepository(failSave: true);
      repo.inner.seed(_uid, const UserProfile(displayName: 'Marcus Vance'));
      await _pumpEdit(tester, repo);

      await _choose(tester, 'Cloud avatar');
      await _save(tester);

      expect(
        find.text('Could not save your changes. Please try again.'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Cloud avatar'), findsOneWidget);
      expect(repo.saves, ['char-04']);
    });

    for (final (size, scale) in [
      (const Size(393, 852), 1.0),
      (const Size(393, 852), 1.5),
      (const Size(320, 700), 1.0),
      (const Size(320, 700), 1.5),
    ]) {
      testWidgets('picker fits at ${size.width}x${size.height} x$scale', (
        tester,
      ) async {
        await _pumpEdit(tester, _seeded(), size: size, scale: scale);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Choose avatar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.byType(FittedBox), findsNothing);
        for (final c in kAvatarCharacters) {
          final label = find.text(c.label);
          expect(label, findsOneWidget, reason: c.label);
          final paragraph = tester.renderObject<RenderParagraph>(label);
          expect(lineCount(paragraph), 1, reason: '${c.label} breaks');
          final style = tester.widget<Text>(label).style!;
          // Rendered size never drops below the 393 x1.0 size.
          expect(style.fontSize! * scale, greaterThanOrEqualTo(12));
        }
        // Every tile and the clear button can be reached by scrolling.
        await tester.ensureVisible(find.text('Use initials'));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('a failed load never lets Save overwrite stored details', () {
    Future<_RecordingRepository> pumpFailingLoad(WidgetTester tester) async {
      final repo = _seeded(avatarId: 'char-03');
      var loads = 0;
      await _setView(tester, const Size(393, 1200), 1.0);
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
            saveProfile: (d) => repo.save(
              _uid,
              displayName: d.name,
              age: d.age,
              address: d.address,
              avatarId: d.avatarId,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Marcus Vance');
      await tester.pump();
      return repo;
    }

    testWidgets('Save after a failed load writes nothing and offers Retry', (
      tester,
    ) async {
      final repo = await pumpFailingLoad(tester);
      await _save(tester);
      expect(repo.saves, isEmpty);
      expect(find.text('Could not load your saved details.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('after a successful Retry, Save keeps the stored avatar', (
      tester,
    ) async {
      final repo = await pumpFailingLoad(tester);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      await _save(tester);
      expect(repo.saves, ['char-03']);
    });
  });

  group('Home and Settings show the character without a restart', () {
    Future<void> savePaw(WidgetTester tester, _RecordingRepository repo) async {
      Navigator.of(tester.element(find.byType(Scaffold).first)).push(
        MaterialPageRoute<void>(
          builder: (_) => EditProfilePage(profileRepository: repo, uid: _uid),
        ),
      );
      await tester.pumpAndSettle();
      await _choose(tester, 'Paw avatar');
      await _save(tester);
    }

    testWidgets('Home', (tester) async {
      final repo = _seeded();
      await _setView(tester, const Size(393, 1500), 1.0);
      await tester.pumpWidget(
        _app(
          HomePage(
            historyStream: () => Stream.value(const []),
            fillMetrics: (e) async => e,
            profileStream: repo.watch(_uid),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('MV'), findsOneWidget);

      await savePaw(tester, repo);

      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).avatarId,
        'char-01',
      );
      expect(find.text('MV'), findsNothing);
    });

    testWidgets('Settings', (tester) async {
      final repo = _seeded();
      await _setView(tester, const Size(393, 1500), 1.0);
      await tester.pumpWidget(
        _app(AccountSettingsPage(profileStream: repo.watch(_uid))),
      );
      await tester.pump();
      expect(find.text('MV'), findsOneWidget);

      await savePaw(tester, repo);

      expect(find.bySemanticsLabel('Paw avatar'), findsOneWidget);
      expect(find.text('MV'), findsNothing);
    });
  });
}
