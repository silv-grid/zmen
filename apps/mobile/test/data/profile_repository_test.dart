import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/models/user_profile.dart';
import 'package:zmen_mobile/data/repositories/fake_profile_repository.dart';
import 'package:zmen_mobile/data/repositories/profile_repository.dart';

void main() {
  group('avatar allow-list', () {
    test('has char-01 to char-12', () {
      expect(kAvatarIds.length, 12);
      expect(kAvatarIds.first, 'char-01');
      expect(kAvatarIds.last, 'char-12');
    });

    test('parseAvatarId keeps known ids and maps the rest to null', () {
      expect(parseAvatarId('char-07'), 'char-07');
      expect(parseAvatarId('char-13'), isNull);
      expect(parseAvatarId(''), isNull);
      expect(parseAvatarId(3), isNull);
      expect(parseAvatarId(null), isNull);
      expect(parseAvatarId(['char-01']), isNull);
    });
  });

  group('UserProfile.fromMap', () {
    test('reads every field', () {
      final p = UserProfile.fromMap({
        'displayName': 'Juan',
        'age': 34,
        'address': 'QC',
        'avatarId': 'char-03',
      });
      expect(
        p,
        const UserProfile(
          displayName: 'Juan',
          age: '34',
          address: 'QC',
          avatarId: 'char-03',
        ),
      );
    });

    test('old data without the new fields has no avatar', () {
      final p = UserProfile.fromMap({'displayName': 'Juan'});
      expect(p.avatarId, isNull);
      expect(p.age, '');
      expect(p.address, '');
    });

    test('an unknown avatar id reads as null', () {
      expect(UserProfile.fromMap({'avatarId': 'zzz'}).avatarId, isNull);
    });
  });

  group('profileUpdateData', () {
    test('writes all fields and updatedAt for a chosen avatar', () {
      final data = profileUpdateData(
        displayName: 'A',
        age: '30',
        address: 'B',
        avatarId: 'char-02',
      );
      expect(data['displayName'], 'A');
      expect(data['age'], '30');
      expect(data['address'], 'B');
      expect(data['avatarId'], 'char-02');
      expect(data['updatedAt'], isA<FieldValue>());
    });

    test('null avatar deletes the field', () {
      final data = profileUpdateData(
        displayName: 'A',
        age: '',
        address: '',
        avatarId: null,
      );
      expect(data.containsKey('avatarId'), isTrue);
      expect(data['avatarId'], isA<FieldValue>());
    });

    test('unknown avatar throws before producing data', () {
      expect(
        () => profileUpdateData(
          displayName: 'A',
          age: '',
          address: '',
          avatarId: 'bad',
        ),
        throwsArgumentError,
      );
    });
  });

  group('FakeProfileRepository', () {
    late FakeProfileRepository repo;
    setUp(() => repo = FakeProfileRepository());

    test('load returns null for an unknown uid', () async {
      expect(await repo.load('u1'), isNull);
    });

    test('save then load round-trips including the avatar', () async {
      await repo.save(
        'u1',
        displayName: 'A',
        age: '30',
        address: 'B',
        avatarId: 'char-09',
      );
      expect(
        await repo.load('u1'),
        const UserProfile(
          displayName: 'A',
          age: '30',
          address: 'B',
          avatarId: 'char-09',
        ),
      );
    });

    test('saving a null avatar clears it', () async {
      await repo.save(
        'u1',
        displayName: 'A',
        age: '',
        address: '',
        avatarId: 'char-01',
      );
      await repo.save(
        'u1',
        displayName: 'A',
        age: '',
        address: '',
        avatarId: null,
      );
      expect((await repo.load('u1'))!.avatarId, isNull);
    });

    test('an unknown avatar throws and writes nothing', () async {
      await repo.save(
        'u1',
        displayName: 'A',
        age: '',
        address: '',
        avatarId: 'char-01',
      );
      await expectLater(
        repo.save(
          'u1',
          displayName: 'Changed',
          age: '',
          address: '',
          avatarId: 'bad',
        ),
        throwsArgumentError,
      );
      final p = await repo.load('u1');
      expect(p!.displayName, 'A');
      expect(p.avatarId, 'char-01');
    });

    test('watch emits the current and later profiles', () async {
      final events = <UserProfile?>[];
      final sub = repo.watch('u1').listen(events.add);
      await Future<void>.delayed(Duration.zero);
      await repo.save(
        'u1',
        displayName: 'A',
        age: '',
        address: '',
        avatarId: 'char-04',
      );
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(events.first, isNull);
      expect(events.last!.avatarId, 'char-04');
    });

    test('profiles are per uid', () async {
      await repo.save(
        'u1',
        displayName: 'A',
        age: '',
        address: '',
        avatarId: 'char-01',
      );
      expect(await repo.load('u2'), isNull);
    });
  });

  test('FakeProfileRepository.seed preloads a profile', () async {
    final repo = FakeProfileRepository()
      ..seed('u1', const UserProfile(displayName: 'S', avatarId: 'char-02'));
    expect((await repo.load('u1'))!.avatarId, 'char-02');
  });
}
