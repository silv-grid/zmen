/// The avatar characters a user can pick (docs/FIRESTORE_SCHEMA.md). The same
/// list is enforced by `firebase/firestore.rules`; change both together.
const List<String> kAvatarIds = [
  'char-01',
  'char-02',
  'char-03',
  'char-04',
  'char-05',
  'char-06',
  'char-07',
  'char-08',
  'char-09',
  'char-10',
  'char-11',
  'char-12',
];

/// Maps a stored value to a known avatar id, or null (initials avatar) when it
/// is missing, not a string, or not in [kAvatarIds]. Old clients and data keep
/// working because anything unrecognised simply reads as "no avatar".
String? parseAvatarId(Object? raw) =>
    raw is String && kAvatarIds.contains(raw) ? raw : null;

/// The editable fields of `users/{uid}`. [age] stays a string, as Edit
/// Profile stores it today.
class UserProfile {
  const UserProfile({
    this.displayName = '',
    this.age = '',
    this.address = '',
    this.avatarId,
  });

  factory UserProfile.fromMap(Map<String, dynamic> data) => UserProfile(
    displayName: data['displayName']?.toString() ?? '',
    age: data['age']?.toString() ?? '',
    address: data['address']?.toString() ?? '',
    avatarId: parseAvatarId(data['avatarId']),
  );

  final String displayName;
  final String age;
  final String address;

  /// Null means the initials avatar.
  final String? avatarId;

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.displayName == displayName &&
      other.age == age &&
      other.address == address &&
      other.avatarId == avatarId;

  @override
  int get hashCode => Object.hash(displayName, age, address, avatarId);
}
