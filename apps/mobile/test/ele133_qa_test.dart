import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';

/// ELE-133 QA2: reloadAndCheckVerified force-refreshes the ID token once per
/// uid after the user shows as verified, retries a failed refresh, and never
/// throws.
class _FakeUser implements User {
  _FakeUser(
    this._auth, {
    required this.uid,
    this.verified = false,
    this.verifyOnReload = false,
    this.reloadError,
  });

  final _FakeAuth _auth;
  final bool verifyOnReload;
  final Object? reloadError;
  bool verified;
  int reloads = 0;
  int forcedRefreshes = 0;
  int plainTokenCalls = 0;

  /// Errors thrown by the next getIdToken(true) calls, consumed in order.
  final List<Object> refreshErrors = [];

  /// When set, getIdToken(true) waits for this before completing.
  Completer<void>? refreshGate;

  @override
  final String uid;

  @override
  bool get emailVerified => verified;

  @override
  Future<void> reload() async {
    reloads++;
    if (reloadError != null) throw reloadError!;
    if (verifyOnReload) verified = true;
    _auth.userController.add(this);
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    if (!forceRefresh) {
      plainTokenCalls++;
      return 'cached';
    }
    forcedRefreshes++;
    if (refreshGate != null) await refreshGate!.future;
    if (refreshErrors.isNotEmpty) throw refreshErrors.removeAt(0);
    return 'fresh';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth implements FirebaseAuth {
  final userController = StreamController<User?>.broadcast();

  @override
  User? currentUser;

  @override
  Stream<User?> userChanges() => userController.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeAuth auth;
  late AuthRepository repo;

  setUp(() {
    auth = _FakeAuth();
    repo = AuthRepository(auth: auth);
  });

  test('without Firebase: false, no refresh attempted', () async {
    expect(await AuthRepository().reloadAndCheckVerified(), isFalse);
  });

  test('signed out: false', () async {
    expect(await repo.reloadAndCheckVerified(), isFalse);
  });

  test('unverified user is never refreshed, across checks', () async {
    final user = _FakeUser(auth, uid: 'a');
    auth.currentUser = user;
    for (var i = 0; i < 3; i++) {
      expect(await repo.reloadAndCheckVerified(), isFalse);
    }
    expect(user.reloads, 3);
    expect(user.forcedRefreshes, 0);
  });

  test('reload failure: false and no refresh', () async {
    final user = _FakeUser(
      auth,
      uid: 'a',
      verified: true,
      reloadError: FirebaseAuthException(code: 'network-request-failed'),
    );
    auth.currentUser = user;
    expect(await repo.reloadAndCheckVerified(), isFalse);
    expect(user.forcedRefreshes, 0);
  });

  test('reload throwing a non-Exception: false and no refresh', () async {
    final user = _FakeUser(
      auth,
      uid: 'a',
      verified: true,
      reloadError: StateError('boom'),
    );
    auth.currentUser = user;
    expect(await repo.reloadAndCheckVerified(), isFalse);
    expect(user.forcedRefreshes, 0);
  });

  test('refresh is forced (not cached) once when user becomes verified, '
      'not again on later checks', () async {
    final user = _FakeUser(auth, uid: 'a');
    auth.currentUser = user;
    expect(await repo.reloadAndCheckVerified(), isFalse);
    expect(user.forcedRefreshes, 0);

    user.verified = true;
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 1);
    expect(user.plainTokenCalls, 0);

    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 1);
  });

  test('refresh completes before reloadAndCheckVerified returns', () async {
    final user = _FakeUser(auth, uid: 'a', verifyOnReload: true);
    user.refreshGate = Completer<void>();
    auth.currentUser = user;
    var done = false;
    final result = repo.reloadAndCheckVerified().then((v) {
      done = true;
      return v;
    });
    await pumpEventQueue();
    expect(user.forcedRefreshes, 1);
    expect(done, isFalse, reason: 'must await the refresh before returning');
    user.refreshGate!.complete();
    expect(await result, isTrue);
  });

  test('failed refresh returns true, never throws, and is retried on the '
      'next check until it succeeds', () async {
    final user = _FakeUser(auth, uid: 'a', verified: true);
    user.refreshErrors.addAll([
      FirebaseAuthException(code: 'network-request-failed'),
      FirebaseAuthException(code: 'internal-error'),
    ]);
    auth.currentUser = user;

    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 1);
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 2);
    // Third attempt succeeds.
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 3);
    // Then no more refreshes.
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 3);
  });

  test('refresh throwing a non-Exception still returns true and retries',
      () async {
    final user = _FakeUser(auth, uid: 'a', verified: true);
    user.refreshErrors.add(StateError('not an Exception'));
    auth.currentUser = user;

    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 1);
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 2);
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 2);
  });

  test('per uid: user B verifying after user A gets its own refresh',
      () async {
    final a = _FakeUser(auth, uid: 'a', verified: true);
    auth.currentUser = a;
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(a.forcedRefreshes, 1);

    auth.currentUser = null; // A signs out.
    expect(await repo.reloadAndCheckVerified(), isFalse);

    final b = _FakeUser(auth, uid: 'b');
    auth.currentUser = b;
    expect(await repo.reloadAndCheckVerified(), isFalse);
    expect(b.forcedRefreshes, 0);
    b.verified = true;
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(b.forcedRefreshes, 1);
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(b.forcedRefreshes, 1);
    expect(a.forcedRefreshes, 1);
  });

  test('user already verified at start gets one refresh per repository '
      'instance (accepted trade-off)', () async {
    final user = _FakeUser(auth, uid: 'a', verified: true);
    auth.currentUser = user;
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(await AuthRepository(auth: auth).reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, 2);
  });

  test('concurrent checks both return true; refresh recorded afterwards',
      () async {
    final user = _FakeUser(auth, uid: 'a', verified: true);
    user.refreshGate = Completer<void>();
    auth.currentUser = user;
    final first = repo.reloadAndCheckVerified();
    final second = repo.reloadAndCheckVerified();
    await pumpEventQueue();
    user.refreshGate!.complete();
    expect(await Future.wait([first, second]), [true, true]);
    // Overlapping checks may each refresh (harmless); never more than one
    // per in-flight check, and none after a success.
    expect(user.forcedRefreshes, inInclusiveRange(1, 2));
    final before = user.forcedRefreshes;
    expect(await repo.reloadAndCheckVerified(), isTrue);
    expect(user.forcedRefreshes, before);
  });
}
