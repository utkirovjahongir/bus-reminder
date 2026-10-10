import 'dart:math' as math;

/// A place as latitude and longitude, the order MapKit uses too
/// (`lib/core/map/mapkit_geo.dart` is the only place that converts).
final class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'GeoPoint($lat, $lng)';
}

/// A latitude/longitude rectangle, e.g. what the map shows.
final class GeoBox {
  const GeoBox({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  });

  /// The smallest box holding every point (a rotated map's corners too).
  factory GeoBox.around(Iterable<GeoPoint> points) {
    final list = points.toList();
    if (list.isEmpty) throw ArgumentError('no points');
    return GeoBox(
      south: list.map((p) => p.lat).reduce(math.min),
      west: list.map((p) => p.lng).reduce(math.min),
      north: list.map((p) => p.lat).reduce(math.max),
      east: list.map((p) => p.lng).reduce(math.max),
    );
  }

  final double south;
  final double west;
  final double north;
  final double east;

  GeoPoint get centre => GeoPoint((south + north) / 2, (west + east) / 2);

  bool contains(GeoPoint p) =>
      p.lat >= south && p.lat <= north && p.lng >= west && p.lng <= east;
}

/// Flat-earth distance: exact enough across a city.
double metresBetween(GeoPoint a, GeoPoint b) {
  const metresPerDegree = 111320.0;
  final dLat = (a.lat - b.lat) * metresPerDegree;
  final dLng =
      (a.lng - b.lng) * metresPerDegree * math.cos(a.lat * math.pi / 180);
  return math.sqrt(dLat * dLat + dLng * dLng);
}
