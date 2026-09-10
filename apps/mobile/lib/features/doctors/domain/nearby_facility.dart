/// One healthcare facility from OpenStreetMap's Overpass API.
class NearbyFacility {
  const NearbyFacility({
    required this.id,
    required this.name,
    required this.category,
    required this.lat,
    required this.lon,
    this.phone,
    this.address,
  });

  factory NearbyFacility.fromOverpassElement(Map<String, dynamic> element) {
    final tags = (element['tags'] as Map<String, dynamic>?) ?? const {};
    final lat = (element['lat'] ?? element['center']?['lat']) as num?;
    final lon = (element['lon'] ?? element['center']?['lon']) as num?;

    final street = tags['addr:street'] as String?;
    final city = tags['addr:city'] as String?;
    final address = [
      street,
      city,
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');

    return NearbyFacility(
      id: '${element['type']}/${element['id']}',
      name: (tags['name'] as String?)?.trim().isNotEmpty == true
          ? tags['name'] as String
          : 'Unnamed facility',
      category: tags['healthcare:speciality'] == 'urology'
          ? 'Urology'
          : (tags['amenity'] == 'hospital' ? 'Hospital' : 'Clinic'),
      lat: (lat ?? 0).toDouble(),
      lon: (lon ?? 0).toDouble(),
      phone: tags['phone'] as String? ?? tags['contact:phone'] as String?,
      address: address.isEmpty ? null : address,
    );
  }

  final String id;
  final String name;
  final String category;
  final double lat;
  final double lon;
  final String? phone;
  final String? address;
}
