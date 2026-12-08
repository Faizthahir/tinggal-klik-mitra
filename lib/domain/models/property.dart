class Property {
  const Property({
    required this.id,
    required this.name,
    required this.address,
    required this.district,
    required this.type,
    required this.monthlyPrice,
    required this.rating,
    required this.facilities,
    this.roomId = '',
    this.description = '',
    this.latitude = -0.9147,
    this.longitude = 100.4668,
  });
  final String id, name, address, district, type, description;
  final int monthlyPrice;
  final double rating, latitude, longitude;
  final String roomId;
  final List<String> facilities;

  factory Property.fromJson(Map<String, dynamic> json) {
    final location = json['location'];
    var latitude = -0.9147;
    var longitude = 100.4668;
    if (location is Map<String, dynamic> && location['coordinates'] is List) {
      final coordinates = location['coordinates'] as List;
      if (coordinates.length >= 2) {
        longitude = (coordinates[0] as num).toDouble();
        latitude = (coordinates[1] as num).toDouble();
      }
    }
    return Property(
      id: json['id'].toString(),
      name: json['name'] as String? ?? 'Kos',
      address: json['address'] as String? ?? '',
      district: json['district'] as String? ?? '',
      type: json['property_type'] as String? ?? 'campur',
      monthlyPrice: (json['price_monthly'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      latitude: latitude,
      longitude: longitude,
      facilities:
          (json['facilities'] as List?)?.whereType<String>().toList() ?? [],
      roomId: json['room_id'] as String? ?? '',
      description: json['description'] as String? ?? '',
    );
  }
}
