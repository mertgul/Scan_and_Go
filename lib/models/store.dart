class Store {
  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double radiusInMeters;
  final List<List<int>>? mapLayout;

  Store({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.radiusInMeters = 50.0,
    this.mapLayout,
  });

  factory Store.fromMap(Map<String, dynamic> map) {
    List<List<int>>? layout;
    if (map['mapLayout'] != null) {
      try {
        final List<dynamic> outer = map['mapLayout'];
        layout = outer.map((row) => (row as List<dynamic>).map((val) => (val as num).toInt()).toList()).toList();
      } catch (_) {}
    }
    return Store(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      address: map['address'] ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      radiusInMeters: (map['radiusInMeters'] as num?)?.toDouble() ?? 50.0,
      mapLayout: layout,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'radiusInMeters': radiusInMeters,
      'mapLayout': mapLayout,
    };
  }
}
