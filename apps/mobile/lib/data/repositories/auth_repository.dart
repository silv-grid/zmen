import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/firebase_status.dart';

/// Wraps Firebase Auth plus the `/users/{uid}` profile document created at
/// signup (docs/FIRESTORE_SCHEMA.md).
///
/// When Firebase is not configured, [authStateChanges] and [userChanges] emit
/// a single null so
/// `AuthGate` settles on the login screen instead of hanging on a spinner
/// forever, and the write methods throw a message the UI can show.
class AuthRepository {
  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _injectedAuth = auth,
      _injectedFirestore = firestore;

  final FirebaseAuth? _injectedAuth;
  final FirebaseFirestore? _injectedFirestore;

  bool get _available => FirebaseStatus.isReady || _injectedAuth != null;

  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  Stream<User?> get authStateChanges =>
      _available ? _auth.authStateChanges() : Stream.value(null);

  /// Like [authStateChanges], but also emits after [User.reload] and profile
  /// changes, so a gate can leave Verify Email once the user has verified.
  Stream<User?> get userChanges =>
      _available ? _auth.userChanges() : Stream.value(null);

  /// Uids whose ID token was force-refreshed after they showed as verified.
  final Set<String> _verifiedTokenUids = {};

  /// Reloads the current user and returns its emailVerified. Returns false
  /// when signed out, without Firebase, or when the reload fails (offline,
  /// FirebaseAuthException); never throws.
  ///
  /// The first time a user shows as verified, the ID token is refreshed so
  /// its email_verified claim (checked by firestore.rules) is true for the
  /// next write. A failed refresh still returns true and retries next check.
  Future<bool> reloadAndCheckVerified() async {
    if (!_available) return false;
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
    } catch (_) {
      return false;
    }
    final current = _auth.currentUser;
    if (current == null || !current.emailVerified) return false;
    if (!_verifiedTokenUids.contains(current.uid)) {
      try {
        await current.getIdToken(true);
        _verifiedTokenUids.add(current.uid);
      } catch (_) {}
    }
    return true;
  }

  User? get currentUser => _available ? _auth.currentUser : null;

  void _requireFirebase() {
    if (!_available) {
      throw FirebaseAuthException(
        code: 'not-configured',
        message: FirebaseStatus.notConfiguredMessage,
      );
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _requireFirebase();

    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = credential.user;
    if (user == null) return;

    await user.updateDisplayName(displayName);
    await user.sendEmailVerification();

    await _firestore.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'email': email,
      'displayName': displayName,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signIn({required String email, required String password}) {
    _requireFirebase();
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> sendPasswordReset(String email) {
    _requireFirebase();
    return _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> resendVerificationEmail() =>
      _available ? (_auth.currentUser?.sendEmailVerification() ?? Future.value())
                 : Future.value();

  Future<void> signOut() => _available ? _auth.signOut() : Future.value();
}
