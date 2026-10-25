/// Why no address could be produced. None of these block editing or saving.
enum AddressFailure { noResult, offline, timeout, serviceError }

sealed class AddressLookupResult {
  const AddressLookupResult();
}

/// A short single-line address, for example "Street, Barangay, City".
final class AddressFound extends AddressLookupResult {
  const AddressFound(this.address);
  final String address;
}

final class AddressUnavailable extends AddressLookupResult {
  const AddressUnavailable(this.reason);
  final AddressFailure reason;
}

/// Reverse geocoding for pre-filling an empty profile address.
/// Contract: docs/contracts/hospitals.md, "Address lookup (ELE-103)".
///
/// Call-site rules (they keep the lookup inside OpenStreetMap's usage policy
/// and the user's control over their data):
/// * at most once per Edit Profile open, and only when location permission is
///   granted and the address field is empty;
/// * discard the result if the field was edited or filled in the meantime;
///   never overwrite a saved or user-edited address;
/// * only fill the field. Saving stays an explicit user action.
///
/// The coordinates are sent only to the geocoder. Implementations never log
/// or store them, and never put them in an exception message.
abstract interface class AddressLookup {
  /// Never throws for an expected failure; returns [AddressUnavailable].
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position);
}
