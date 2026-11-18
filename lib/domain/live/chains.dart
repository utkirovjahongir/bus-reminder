import '../model/route_pattern.dart';
import 'live_params.dart';
import 'time_math.dart';
import 'travel_model.dart';

export 'time_math.dart';

/// A bus of a pattern seen at one of its stops (docs/SPEC.md §10).
final class Sighting {
  const Sighting({
    required this.patternId,
    required this.index,
    required this.at,
    this.weight = nearWeight,
  });

  /// The phone said it was at the stop.
  static const nearWeight = 1.0;

  /// No location: the tap is trusted less.
  static const unknownWeight = 0.6;

  final String patternId;

  /// The stop's position in the pattern.
  final int index;
  final DateTime at;
  final double weight;

  @override
  String toString() => 'Sighting($patternId #$index $at w$weight)';
}

/// One bus: its sightings in time order, each further along the pattern.
final class Chain {
  Chain(Sighting first) : sightings = [first];

  final List<Sighting> sightings;

  Sighting get last => sightings.last;

  double get weight => sightings.fold(0, (sum, s) => sum + s.weight);
}

/// Taps at one stop within [LiveParams.duplicateMin] of each other: one
/// sighting at their weighted mean time, with their weights added.
List<Sighting> mergeDuplicates(List<Sighting> sightings, LiveParams params) {
  final sorted = [...sightings]..sort((a, b) => a.at.compareTo(b.at));
  final open = <int, List<Sighting>>{};
  final groups = <List<Sighting>>[];
  for (final s in sorted) {
    final group = open[s.index];
    if (group != null &&
        minutesBetween(group.first.at, s.at) <= params.duplicateMin) {
      group.add(s);
    } else {
      final fresh = [s];
      open[s.index] = fresh;
      groups.add(fresh);
    }
  }
  return [
    for (final g in groups)
      if (g.length == 1) g.single else _mean(g),
  ]..sort((a, b) => a.at.compareTo(b.at));
}

Sighting _mean(List<Sighting> group) {
  final weight = group.fold<double>(0, (sum, s) => sum + s.weight);
  final origin = group.first.at;
  final offset =
      group.fold<double>(
        0,
        (sum, s) => sum + s.weight * minutesBetween(origin, s.at),
      ) /
      weight;
  return Sighting(
    patternId: group.first.patternId,
    index: group.first.index,
    at: plusMinutes(origin, offset),
    weight: weight,
  );
}

/// Groups [sightings] of [pattern] into buses (docs/SPEC.md §10, Chains):
/// in time order, each joins the chain whose bus should be closest to it,
/// relative to the tolerance, or starts a new one.
List<Chain> buildChains(
  RoutePattern pattern,
  List<Sighting> sightings,
  TravelModel model,
) {
  final params = model.params;
  final chains = <Chain>[];
  // Chains whose bus is too far back in time to be joined any more drop out
  // of the search: sightings come in time order.
  final reach = params.maxLinkMin * (1 + params.tolPerMin) + params.tolBaseMin;
  final active = <Chain>[];
  for (final s in mergeDuplicates(sightings, params)) {
    active.removeWhere((c) => minutesBetween(c.last.at, s.at) > reach);
    Chain? best;
    var bestScore = double.infinity;
    for (final c in active) {
      final last = c.last;
      if (last.index >= s.index) continue;
      final t = model.minutes(pattern, last.index, s.index, last.at);
      if (t > params.maxLinkMin) continue;
      final gap = (minutesBetween(last.at, s.at) - t).abs();
      final tol = params.tolBaseMin + params.tolPerMin * t;
      if (gap > tol) continue;
      final score = gap / tol;
      if (score < bestScore) (best, bestScore) = (c, score);
    }
    if (best == null) {
      final fresh = Chain(s);
      chains.add(fresh);
      active.add(fresh);
    } else {
      best.sightings.add(s);
    }
  }
  return chains;
}
