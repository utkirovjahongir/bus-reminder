import '../geo/geo.dart';

/// A bus stop from the bundled stops data (docs/SPEC.md §7). The two sides
/// of a road are two stops; [towardsUz] / [towardsRu] tell them apart.
final class Stop {
  const Stop({
    required this.id,
    required this.nameUz,
    required this.nameRu,
    this.towardsUz,
    this.towardsRu,
    required this.lat,
    required this.lng,
    required this.buses,
  });

  /// Stable across data versions, e.g. `osm:n123456789`.
  final String id;
  final String nameUz;
  final String nameRu;
  final String? towardsUz;
  final String? towardsRu;
  final double lat;
  final double lng;

  /// Bus numbers that call here, e.g. `51`, `17T`.
  final List<String> buses;

  String name(String languageCode) => languageCode == 'ru' ? nameRu : nameUz;

  String? towards(String languageCode) =>
      languageCode == 'ru' ? towardsRu : towardsUz;

  GeoPoint get point => GeoPoint(lat, lng);
}
