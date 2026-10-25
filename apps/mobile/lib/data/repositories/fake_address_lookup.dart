import '../../features/profile/domain/address_lookup.dart';

/// Scripted [AddressLookup] for tests. Records how often it was called but
/// never the coordinates.
class FakeAddressLookup implements AddressLookup {
  FakeAddressLookup([this.result = const AddressFound('Test Street, Manila')]);

  AddressLookupResult result;
  int calls = 0;

  @override
  Future<AddressLookupResult> addressFor(
    ({double lat, double lon}) position,
  ) async {
    calls++;
    return result;
  }
}
