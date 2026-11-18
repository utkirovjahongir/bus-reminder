import 'dart:convert';

import '../../domain/model/route_pattern.dart';
import '../../domain/model/stop.dart';

/// `assets/stops_tashkent.json` (docs/SPEC.md §7).
final class StopsAsset {
  const StopsAsset({
    required this.dataVersion,
    required this.stops,
    this.patterns = const [],
    this.replacedIds = const {},
  });

  static const path = 'assets/stops_tashkent.json';

  /// Seeding runs again only when this grows.
  final int dataVersion;
  final List<Stop> stops;

  /// Each bus in each direction (dataVersion 3 and later).
  final List<RoutePattern> patterns;

  /// Old stop id → its successor (docs/SPEC.md §7, Replaced ids).
  final Map<String, String> replacedIds;

  /// Throws [FormatException] on anything that is not the SPEC shape: a bad
  /// asset must fail the tests, not reach a phone.
  factory StopsAsset.parse(String json) {
    final data = jsonDecode(json);
    if (data case {
      'dataVersion': final int version,
      'stops': final List<Object?> stops,
    }) {
      final parsed = [for (final s in stops) _stop(s)];
      final ids = {for (final s in parsed) s.id};
      final replaced = data['replacedIds'];
      return StopsAsset(
        dataVersion: version,
        stops: parsed,
        patterns: [
          for (final p in data['patterns'] as List<Object?>? ?? const [])
            _pattern(p, ids),
        ],
        replacedIds: replaced is Map
            ? {
                for (final MapEntry(:key, :value) in replaced.entries)
                  key as String: value as String,
              }
            : const {},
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

  static RoutePattern _pattern(Object? json, Set<String> stopIds) {
    if (json case {
      'id': final String id,
      'ref': final String ref,
      'from': {'uz': final String fromUz, 'ru': final String fromRu},
      'to': {'uz': final String toUz, 'ru': final String toRu},
      'stops': final List<Object?> stops,
      'metres': final List<Object?> metres,
    }) {
      final calls = [for (final s in stops) s as String];
      final unknown = calls.where((s) => !stopIds.contains(s));
      if (unknown.isNotEmpty) {
        throw FormatException('Pattern $id calls at unknown stops', unknown);
      }
      try {
        return RoutePattern(
          id: id,
          ref: ref,
          fromUz: fromUz,
          fromRu: fromRu,
          toUz: toUz,
          toRu: toRu,
          stopIds: calls,
          segmentMetres: [for (final m in metres) (m as num).round()],
          durationMin: (json['durationMin'] as num?)?.round(),
        );
      } on ArgumentError catch (e) {
        throw FormatException('${e.message}', id);
      }
    }
    throw FormatException('Not a pattern', json);
  }
}
