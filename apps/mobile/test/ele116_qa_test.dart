// QA2 tests for ELE-116 (avatarId on the user profile).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/models/user_profile.dart';
import 'package:zmen_mobile/data/repositories/fake_profile_repository.dart';
import 'package:zmen_mobile/data/repositories/profile_repository.dart';

void main() {
  group('kAvatarIds / parseAvatarId', () {
    test('is exactly char-01..char-12 in order', () {
      expect(kAvatarIds, [
        for (var i = 1; i <= 12; i++) 'char-${i.toString().padLeft(2, '0')}',
      ]);
    });

    test('every known id round-trips', () {
      for (final id in kAvatarIds) {
        expect(parseAvatarId(id), id);
      }
    });

    test(
      'case variants, whitespace, 13th id, empty and long strings read as null',
      () {
        for (final bad in [
          'CHAR-01',
          'Char-01',
          ' char-01',
          'char-01 ',
          'char-13',
          'char-1',
          'char_01',
          '',
          'x' * 5000,
        ]) {
          expect(parseAvatarId(bad), isNull, reason: bad);
        }
      },
    );

    test('non-strings read as null', () {
      for (final bad in <Object?>[
        null,
        1,
        1.5,
        true,
        ['char-01'],
        {'a': 1},
      ]) {
        expect(parseAvatarId(bad), isNull, reason: '$bad');
      }
    });

    test(
      'UserProfile.fromMap tolerates a non-string avatar and keeps other fields',
      () {
        final p = UserProfile.fromMap({
          'displayName': 'A',
          'age': 30,
          'address': 'B',
          'avatarId': 7,
        });
        expect(p.avatarId, isNull);
        expect(p.displayName, 'A');
        expect(p.age, '30');
        expect(p.address, 'B');
      },
    );
  });

  group('profileUpdateData', () {
    test(
      'valid avatar is written verbatim, with updatedAt as a server timestamp',
      () {
        final data = profileUpdateData(
          displayName: 'N',
          age: '1',
          address: 'A',
          avatarId: 'char-12',
        );
        expect(data['avatarId'], 'char-12');
        expect(data['updatedAt'], isA<FieldValue>());
        expect(data.keys.toSet(), {
          'displayName',
          'age',
          'address',
          'avatarId',
          'updatedAt',
        });
      },
    );

    test('null avatar keeps the key and maps it to FieldValue.delete()', () {
      final data = profileUpdateData(
        displayName: 'N',
        age: '1',
        address: 'A',
        avatarId: null,
      );
      expect(data.containsKey('avatarId'), isTrue);
      expect(data['avatarId'], isA<FieldValue>());
      expect(data['avatarId'], FieldValue.delete());
    });

    test('unknown ids throw ArgumentError', () {
      for (final bad in ['char-13', 'CHAR-01', '', ' char-01']) {
        expect(
          () => profileUpdateData(
            displayName: 'N',
            age: '1',
            address: 'A',
            avatarId: bad,
          ),
          throwsArgumentError,
          reason: bad,
        );
      }
    });
  });

  group('FakeProfileRepository', () {
    test(
      'invalid avatar leaves an existing profile unchanged and emits nothing',
      () async {
        final repo = FakeProfileRepository();
        await repo.save(
          'u',
          displayName: 'A',
          age: '1',
          address: 'X',
          avatarId: 'char-03',
        );
        final emitted = <UserProfile?>[];
        final sub = repo.watch('u').listen(emitted.add);
        await Future<void>.delayed(Duration.zero);
        await expectLater(
          repo.save(
            'u',
            displayName: 'B',
            age: '2',
            address: 'Y',
            avatarId: 'bogus',
          ),
          throwsArgumentError,
        );
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();
        expect(emitted.length, 1);
        expect((await repo.load('u'))!.displayName, 'A');
        expect((await repo.load('u'))!.avatarId, 'char-03');
      },
    );

    test(
      'null avatar clears a previously chosen one and watchers see it',
      () async {
        final repo = FakeProfileRepository();
        await repo.save(
          'u',
          displayName: 'A',
          age: '1',
          address: 'X',
          avatarId: 'char-03',
        );
        final expectation = expectLater(
          repo.watch('u').map((p) => p?.avatarId),
          emitsInOrder(['char-03', isNull]),
        );
        await Future<void>.delayed(Duration.zero);
        await repo.save(
          'u',
          displayName: 'A',
          age: '1',
          address: 'X',
          avatarId: null,
        );
        await expectation;
      },
    );

    test('every known id can be saved', () async {
      final repo = FakeProfileRepository();
      for (final id in kAvatarIds) {
        await repo.save(
          'u',
          displayName: 'A',
          age: '1',
          address: 'X',
          avatarId: id,
        );
        expect((await repo.load('u'))!.avatarId, id);
      }
    });
  });

  group('FirestoreProfileRepository without Firebase', () {
    test(
      'watch emits null, load returns null, save throws StateError',
      () async {
        final repo = FirestoreProfileRepository();
        expect(await repo.watch('u').first, isNull);
        expect(await repo.load('u'), isNull);
        await expectLater(
          repo.save(
            'u',
            displayName: 'A',
            age: '1',
            address: 'X',
            avatarId: 'char-01',
          ),
          throwsStateError,
        );
      },
    );

    test(
      'save validates the avatar before the availability check (ArgumentError wins)',
      () async {
        final repo = FirestoreProfileRepository();
        await expectLater(
          repo.save(
            'u',
            displayName: 'A',
            age: '1',
            address: 'X',
            avatarId: 'nope',
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
