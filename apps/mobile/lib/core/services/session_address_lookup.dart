import '../../features/profile/domain/address_lookup.dart';

/// Keeps the first address lookup of an app session and serves it again
/// (ELE-112, contract: docs/contracts/hospitals.md "Address lookup").
///
/// Reopening Edit Profile then costs no new request, and a failed lookup is
/// not retried, which keeps the app inside OpenStreetMap's usage policy.
/// [sessionKey] names who is signed in; when it changes, the kept result is
/// dropped so one user's address is never offered to another.
class SessionAddressLookup implements AddressLookup {
  SessionAddressLookup(this._inner, {this.sessionKey});

  final AddressLookup _inner;
  final Object? Function()? sessionKey;

  Future<AddressLookupResult>? _first;
  AddressLookupResult? _settled;
  Object? _keptFor;
  int _generation = 0;

  /// The kept result once the first lookup has finished, else null. A caller
  /// that has it can skip fetching a position it would only throw away.
  AddressLookupResult? get settled {
    _dropIfSessionChanged();
    return _settled;
  }

  @override
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position) {
    _dropIfSessionChanged();
    return _first ??= _lookup(position);
  }

  Future<AddressLookupResult> _lookup(
    ({double lat, double lon}) position,
  ) async {
    final generation = _generation;
    AddressLookupResult result;
    try {
      result = await _inner.addressFor(position);
    } catch (_) {
      // Still one attempt per session, whatever went wrong.
      result = const AddressUnavailable(AddressFailure.serviceError);
    }
    // If the user changed while this ran, only its own caller gets it.
    if (generation == _generation) _settled = result;
    return result;
  }

  void _dropIfSessionChanged() {
    final key = sessionKey?.call();
    if (_first == null) {
      _keptFor = key;
      return;
    }
    if (key == _keptFor) return;
    _generation++;
    _first = null;
    _settled = null;
    _keptFor = key;
  }
}
