enum NearbyPlaceType { masjid, halalFood }

/// Provenance label for observability (cache / Geoapify / TomTom / Overpass).
enum NearbyPlaceSource {
  cache,
  geoapify,
  tomtom,
  overpass,
}

class NearbyPlace {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final String? address;
  final String? subtitle;
  final NearbyPlaceType type;
  final Map<String, String> tags;
  final NearbyPlaceSource? source;

  const NearbyPlace({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.type,
    this.address,
    this.subtitle,
    this.tags = const {},
    this.source,
  });

  static const double _metersPerMile = 1609.344;
  static const double _feetPerMeter = 3.28084;

  String get distanceLabel {
    final miles = distanceMeters / _metersPerMile;
    if (miles < 0.1) {
      return '${(distanceMeters * _feetPerMeter).round()} ft';
    }
    return '${miles.toStringAsFixed(1)} miles';
  }
}