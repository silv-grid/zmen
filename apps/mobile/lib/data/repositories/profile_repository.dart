import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';
import '../services/firebase_status.dart';

/// Reads and writes the editable profile on `users/{uid}`
/// (docs/FIRESTORE_SCHEMA.md). Auth's display name is not touched here.
abstract class ProfileRepository {
  /// Emits the profile, or null when there is no document or Firebase is not
  /// connected.
  Stream<UserProfile?> watch(String uid);

  Future<UserProfile?> load(String uid);

  /// Writes all fields and `updatedAt` in one update. [avatarId] is required
  /// so every caller states it: null clears the avatar (field deleted), an
  /// unknown id throws [ArgumentError] before anything is written.
  Future<void> save(
    String uid, {
    required String displayName,
    required String age,
    required String address,
    required String? avatarId,
  });
}

/// Throws [ArgumentError] for an id that is neither null nor in [kAvatarIds].
void requireValidAvatar(String? avatarId) {
  if (avatarId != null && parseAvatarId(avatarId) == null) {
    throw ArgumentError.value(avatarId, 'avatarId', 'Unknown avatar id.');
  }
}

/// The map [FirestoreProfileRepository.save] writes.
Map<String, Object?> profileUpdateData({
  required String displayName,
  required String age,
  required String address,
  required String? avatarId,
}) {
  requireValidAvatar(avatarId);
  return {
    'displayName': displayName,
    'age': age,
    'address': address,
    'avatarId': avatarId ?? FieldValue.delete(),
    'updatedAt': FieldValue.serverTimestamp(),
  };
}

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository({FirebaseFirestore? firestore})
    : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  bool get _available => FirebaseStatus.isReady || _injectedFirestore != null;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      (_injectedFirestore ?? FirebaseFirestore.instance)
          .collection('users')
          .doc(uid);

  UserProfile? _parse(DocumentSnapshot<Map<String, dynamic>> snap) {
    final data = snap.data();
    return data == null ? null : UserProfile.fromMap(data);
  }

  @override
  Stream<UserProfile?> watch(String uid) {
    if (!_available) return Stream.value(null);
    return _doc(uid).snapshots().map(_parse);
  }

  @override
  Future<UserProfile?> load(String uid) async {
    if (!_available) return null;
    return _parse(await _doc(uid).get());
  }

  @override
  Future<void> save(
    String uid, {
    required String displayName,
    required String age,
    required String address,
    required String? avatarId,
  }) async {
    final data = profileUpdateData(
      displayName: displayName,
      age: age,
      address: address,
      avatarId: avatarId,
    );
    if (!_available) throw StateError(FirebaseStatus.notConfiguredMessage);
    await _doc(uid).update(data);
  }
}
