import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';

/// A signed-in user whose [reload] flips [emailVerified] (or throws), and
/// pushes itself on the auth's userChanges stream like FlutterFire does.
class _FakeUser implements User {
  _FakeUser(this._auth, {this.verifyOnReload = false, this.reloadError});

  final _FakeAuth _auth;
  final bool verifyOnReload;
  final Object? reloadError;
  bool _verified = false;
  int reloads = 0;

  @override
  bool get emailVerified => _verified;

  @override
  String get uid => 'uid-129';

  @override
  Future<void> reload() async {
    reloads++;
    if (reloadError != null) throw reloadError!;
    if (verifyOnReload) _verified = true;
    _auth.userController.add(this);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth implements FirebaseAuth {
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
  group('without Firebase', () {
    final repo = AuthRepository();

    test('userChanges emits a single null, like authStateChanges', () async {
      expect(await repo.userChanges.toList(), [null]);
      expect(await repo.authStateChanges.toList(), [null]);
    });

    test('reloadAndCheckVerified returns false', () async {
      expect(await repo.reloadAndCheckVerified(), isFalse);
    });
  });

  group('with Firebase', () {
    late _FakeAuth auth;
    late AuthRepository repo;

    setUp(() {
      auth = _FakeAuth();
      repo = AuthRepository(auth: auth);
    });

    test('userChanges is backed by FirebaseAuth.userChanges', () async {
      final user = _FakeUser(auth);
      final first = repo.userChanges.first;
      auth.userController.add(user);
      expect(await first, same(user));
    });

    test('signed out: reloadAndCheckVerified returns false', () async {
      expect(await repo.reloadAndCheckVerified(), isFalse);
    });

    test('unverified user stays false after reload', () async {
      final user = _FakeUser(auth);
      auth.currentUser = user;
      expect(await repo.reloadAndCheckVerified(), isFalse);
      expect(user.reloads, 1);
    });

    test('reload that verifies returns true and userChanges emits the '
        'verified user', () async {
      final user = _FakeUser(auth, verifyOnReload: true);
      auth.currentUser = user;
      final emitted = repo.userChanges.first;

      expect(await repo.reloadAndCheckVerified(), isTrue);
      final u = await emitted;
      expect(u, same(user));
      expect(u!.emailVerified, isTrue);
    });

    test('FirebaseAuthException on reload returns false', () async {
      auth.currentUser = _FakeUser(
        auth,
        reloadError: FirebaseAuthException(code: 'network-request-failed'),
      );
      expect(await repo.reloadAndCheckVerified(), isFalse);
    });

    test('any other error on reload returns false', () async {
      auth.currentUser = _FakeUser(auth, reloadError: StateError('offline'));
      expect(await repo.reloadAndCheckVerified(), isFalse);
    });

    test('authStateChanges is unchanged', () async {
      final user = _FakeUser(auth);
      final first = repo.authStateChanges.first;
      auth.authStateController.add(user);
      expect(await first, same(user));
    });
  });
}
