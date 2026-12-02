import 'package:flutter/widgets.dart';

import '../../../data/models/user_profile.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/profile_repository.dart';

/// Up to two upper-case letters from the username, else the email's first
/// letter, else null (the avatar then shows a person icon).
String? profileInitials(String? name, String? email) {
  final words = (name ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  if (words.isNotEmpty) {
    return words.take(2).map(_firstChar).join().toUpperCase();
  }
  final mail = (email ?? '').trim();
  return mail.isEmpty ? null : _firstChar(mail).toUpperCase();
}

/// The first code point, so an emoji's surrogate pair is never split.
String _firstChar(String s) => String.fromCharCode(s.runes.first);

String? blankToNull(String? s) => (s == null || s.trim().isEmpty) ? null : s;

/// What Home and Settings both show about the signed-in person: the same name,
/// email and initials, so the two screens cannot disagree (ELE-111).
class ProfileSummary {
  const ProfileSummary({this.name, this.email, this.avatarId});

  /// The username, or null when none is saved.
  final String? name;
  final String? email;

  /// The chosen character, or null for the initials avatar.
  final String? avatarId;

  /// With no username the email is the main line.
  String? get title => name ?? email;

  String? get initials => profileInitials(name, email);
}

/// Builds from the saved profile (`ProfileRepository.watch`) as it changes, so
/// an Edit Profile save reaches every screen without a restart. While the
/// profile loads, or if it fails, [fallbackName] and then the signed-in
/// account's own name are shown, so nothing flashes a placeholder.
///
/// Tests inject [auth], [fallbackName] and one of [profileStream] (the stored
/// profile) or [nameStream] (just the stored username), both broadcast streams,
/// instead of touching Firebase.
class ProfileSummaryBuilder extends StatefulWidget {
  const ProfileSummaryBuilder({
    super.key,
    required this.builder,
    this.auth,
    this.fallbackName,
    this.nameStream,
    this.profileStream,
    this.profileRepository,
  });

  final Widget Function(BuildContext context, ProfileSummary summary) builder;
  final AuthRepository? auth;
  final String? fallbackName;
  final Stream<String?>? nameStream;
  final Stream<UserProfile?>? profileStream;
  final ProfileRepository? profileRepository;

  @override
  State<ProfileSummaryBuilder> createState() => _ProfileSummaryBuilderState();
}

class _ProfileSummaryBuilderState extends State<ProfileSummaryBuilder> {
  late final String? _email;
  late final String? _authName;
  late final Stream<UserProfile?>? _profiles;

  @override
  void initState() {
    super.initState();
    final user = (widget.auth ?? AuthRepository()).currentUser;
    _email = blankToNull(user?.email);
    _authName = blankToNull(user?.displayName);
    final uid = user?.uid;
    final names = widget.nameStream;
    _profiles =
        widget.profileStream ??
        (names != null
            ? names.map((n) => n == null ? null : UserProfile(displayName: n))
            : uid == null
            ? null
            : (widget.profileRepository ?? FirestoreProfileRepository()).watch(
                uid,
              ));
  }

  ProfileSummary _summary(UserProfile? stored) => ProfileSummary(
    name:
        blankToNull(stored?.displayName) ??
        blankToNull(widget.fallbackName) ??
        _authName,
    email: _email,
    avatarId: stored?.avatarId,
  );

  @override
  Widget build(BuildContext context) {
    final profiles = _profiles;
    if (profiles == null) return widget.builder(context, _summary(null));
    return StreamBuilder<UserProfile?>(
      stream: profiles,
      builder: (context, snapshot) =>
          widget.builder(context, _summary(snapshot.data)),
    );
  }
}
