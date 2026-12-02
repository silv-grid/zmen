import 'dart:async';

import '../models/user_profile.dart';
import 'profile_repository.dart';

/// In-memory [ProfileRepository] for tests and previews.
class FakeProfileRepository implements ProfileRepository {
  final Map<String, UserProfile> _profiles = {};
  final StreamController<String> _changes = StreamController.broadcast();

  /// Preloads a profile without going through [save].
  void seed(String uid, UserProfile profile) {
    _profiles[uid] = profile;
    _changes.add(uid);
  }

  @override
  Stream<UserProfile?> watch(String uid) {
    StreamSubscription<String>? sub;
    late final StreamController<UserProfile?> controller;
    controller = StreamController<UserProfile?>(
      onListen: () {
        controller.add(_profiles[uid]);
        sub = _changes.stream.listen((changed) {
          if (changed == uid) controller.add(_profiles[uid]);
        });
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<UserProfile?> load(String uid) async => _profiles[uid];

  @override
  Future<void> save(
    String uid, {
    required String displayName,
    required String age,
    required String address,
    required String? avatarId,
  }) async {
    requireValidAvatar(avatarId);
    seed(
      uid,
      UserProfile(
        displayName: displayName,
        age: age,
        address: address,
        avatarId: avatarId,
      ),
    );
  }
}
