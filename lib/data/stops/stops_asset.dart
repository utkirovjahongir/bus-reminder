import 'dart:convert';

import '../../domain/model/stop.dart';

/// `assets/stops_tashkent.json` (docs/SPEC.md §7).
final class StopsAsset {
  const StopsAsset({required this.dataVersion, required this.stops});

  static const path = 'assets/stops_tashkent.json';

  /// Seeding runs again only when this grows.
  final int dataVersion;
  final List<Stop> stops;

  /// Throws [FormatException] on anything that is not the SPEC shape: a bad
  /// asset must fail the tests, not reach a phone.
  factory StopsAsset.parse(String json) {
    final data = jsonDecode(json);
    if (data case {
      'dataVersion': final int version,
      'stops': final List<Object?> stops,
    }) {
      return StopsAsset(
        dataVersion: version,
        stops: [for (final s in stops) _stop(s)],
      );
    }
    throw const FormatException('Not a stops asset');
  }

  static Stop _stop(Object? json) {
    if (json case {
      'id': final String id,
      'name': {'uz': final String nameUz, 'ru': final String nameRu},
      'lat': final num lat,
      'lng': final num lng,
      'buses': final List<Object?> buses,
    }) {
      final towards = json['towards'];
      return Stop(
        id: id,
        nameUz: nameUz,
        nameRu: nameRu,
        towardsUz: towards is Map ? towards['uz'] as String? : null,
        towardsRu: towards is Map ? towards['ru'] as String? : null,
        lat: lat.toDouble(),
        lng: lng.toDouble(),
        buses: [for (final b in buses) b.toString()],
      );
    }
    throw FormatException('Not a stop', json);
  }
}
