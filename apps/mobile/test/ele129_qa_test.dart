import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';

/// ELE-129 QA2: gaps in AuthRepository.userChanges and reloadAndCheckVerified
/// not covered by test/data/auth_repository_test.dart.

/// A user whose [reload] runs [onReload], which may throw synchronously,
/// throw asynchronously or change the auth's currentUser.
class _QaUser implements User {
  _QaUser({this.verified = false, this.onReload});

  final bool verified;
  final FutureOr<void> Function()? onReload;
  int reloads = 0;

  @override
  bool get emailVerified => verified;

  @override
  String get uid => 'qa-129';

  @override
  Future<void> reload() {
    reloads++;
    final result = onReload?.call();
    return result is Future<void> ? result : Future.value();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _QaAuth implements FirebaseAuth {
  final userController = StreamController<User?>.broadcast();
  final authStateController = StreamController<User?>.broadcast();

  @override
  User? currentUser;

  @override
  Stream<User?> userChanges() => userController.stream;

  @override
  Stream<User?> authStateChanges() => authStateController.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _QaAuth auth;
  late AuthRepository repo;

  setUp(() {
    auth = _QaAuth();
    repo = AuthRepository(auth: auth);
  });

  tearDown(() async {
    await auth.userController.close();
    await auth.authStateController.close();
  });

  group('stream wiring', () {
    test('userChanges does not emit on authStateChanges events', () async {
      final seen = <User?>[];
      final sub = repo.userChanges.listen(seen.add);
      auth.authStateController.add(_QaUser());
      await pumpEventQueue();
      expect(seen, isEmpty);

      final user = _QaUser();
      auth.userController.add(user);
      await pumpEventQueue();
      expect(seen, [same(user)]);
      await sub.cancel();
    });

    test('authStateChanges does not emit on userChanges events', () async {
      final seen = <User?>[];
      final sub = repo.authStateChanges.listen(seen.add);
      auth.userController.add(_QaUser());
      await pumpEventQueue();
      expect(seen, isEmpty);

      final user = _QaUser();
      auth.authStateController.add(user);
      await pumpEventQueue();
      expect(seen, [same(user)]);
      await sub.cancel();
    });

    test('without Firebase userChanges emits exactly one null then closes',
        () async {
      final events = <User?>[];
      var done = false;
      AuthRepository().userChanges.listen(events.add, onDone: () => done = true);
      await pumpEventQueue();
      expect(events, [null]);
      expect(done, isTrue);
    });
  });

  group('reloadAndCheckVerified never throws', () {
    test('a non-Exception thrown asynchronously returns false', () async {
      auth.currentUser = _QaUser(
        verified: true,
        onReload: () async => throw 'plain string error',
      );
      await expectLater(repo.reloadAndCheckVerified(), completion(isFalse));
    });

    test('a synchronous throw from reload returns false', () async {
      auth.currentUser = _QaUser(
        verified: true,
        onReload: () => throw ArgumentError('sync'),
      );
      await expectLater(repo.reloadAndCheckVerified(), completion(isFalse));
    });

    test('a user-disabled FirebaseAuthException returns false', () async {
      auth.currentUser = _QaUser(
        verified: true,
        onReload: () async =>
            throw FirebaseAuthException(code: 'user-disabled'),
      );
      await expectLater(repo.reloadAndCheckVerified(), completion(isFalse));
    });
  });

  group('reloadAndCheckVerified reads currentUser after reload', () {
    test('currentUser becoming null during reload returns false', () async {
      final dropping = _QaUser(
        verified: true,
        onReload: () => auth.currentUser = null,
      );
      auth.currentUser = dropping;
      expect(await repo.reloadAndCheckVerified(), isFalse);
      expect(dropping.reloads, 1);
    });

    test('currentUser replaced by a verified user during reload returns true',
        () async {
      final fresh = _QaUser(verified: true);
      final stale = _QaUser(onReload: () => auth.currentUser = fresh);
      auth.currentUser = stale;
      expect(await repo.reloadAndCheckVerified(), isTrue);
      expect(stale.reloads, 1);
    });

    test('an already verified user returns true and reloads once', () async {
      final user = _QaUser(verified: true);
      auth.currentUser = user;
      expect(await repo.reloadAndCheckVerified(), isTrue);
      expect(user.reloads, 1);
    });
  });
}
