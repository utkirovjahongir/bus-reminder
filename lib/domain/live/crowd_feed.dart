import '../model/route_pattern.dart';
import 'chains.dart';

/// A sighting as it travels between phones and a server (docs/SPEC.md §10):
/// the stop by id, never by position, since positions change between stops
/// data versions.
final class CrowdSighting {
  const CrowdSighting({
    required this.patternId,
    required this.stopId,
    required this.dataVersion,
    required this.at,
    this.weight = Sighting.unknownWeight,
  });

  final String patternId;
  final String stopId;

  /// The stops data version the sender's pattern came from.
  final int dataVersion;

  /// UTC.
  final DateTime at;
  final double weight;

  /// This sighting on [pattern]; null when the pattern does not call at the
  /// stop. On a loop: the first call that is not the last stop.
  Sighting? on(RoutePattern pattern) {
    if (pattern.id != patternId) return null;
    final index =
        pattern.boardingIndexOf(stopId) ?? pattern.indicesOf(stopId).lastOrNull;
    return index == null
        ? null
        : Sighting(patternId: patternId, index: index, at: at, weight: weight);
  }
}

/// Where shared sightings come from and go to. The backend is not chosen
/// yet (docs/PLAN.md Phase 8 C); until it is, the app's feed holds only the
/// user's own taps.
abstract interface class CrowdFeed {
  Future<void> submit(CrowdSighting sighting);

  /// Sightings of [patternIds] at or after [since].
  Future<List<CrowdSighting>> recent(Set<String> patternIds, DateTime since);
}
