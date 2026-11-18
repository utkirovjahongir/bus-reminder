import 'dart:math' as math;

import '../model/route_pattern.dart';
import 'chains.dart';
import 'live_params.dart';
import 'time_bin.dart';
import 'travel_model.dart';

/// How much slower (above 1) or faster than the prior a pattern runs in
/// each bin (docs/SPEC.md §10, Travel time). Stateless: the same sightings
/// give the same factors in any order.
///
/// Every pair of sightings that could be one bus (the later one further
/// along, the ratio of the time taken to the prior's within the factor
/// range) gives a ratio. Pairs of one bus agree; pairs of two different
/// buses scatter. The factor is where the ratios are densest: the mode of
/// their weighted density in log space. Chains are not used here: they
/// only link sightings near the prior's prediction, which would keep a slow
/// pattern looking like the prior forever.
Map<(String, TimeBin), double> learnFactors(
  RoutePattern pattern,
  List<Sighting> history,
  LiveParams params,
) {
  final prior = TravelModel(params);
  final sorted = [
    for (final s in history)
      if (s.patternId == pattern.id) s,
  ]..sort((a, b) => a.at.compareTo(b.at));
  final reach = params.learnMaxTakenMin;
  final ratios = <TimeBin, List<(double, double)>>{};
  for (var x = 0; x < sorted.length; x++) {
    final a = sorted[x];
    for (var y = x + 1; y < sorted.length; y++) {
      final b = sorted[y];
      final taken = minutesBetween(a.at, b.at);
      if (taken > reach) break;
      if (b.index <= a.index) continue;
      final expected = prior.priorMinutes(pattern, a.index, b.index, a.at);
      if (expected < params.minLearnMin || expected > params.maxLinkMin) {
        continue;
      }
      final ratio = taken / expected;
      if (ratio < params.minFactor || ratio > params.maxFactor) continue;
      (ratios[binAt(a.at)] ??= []).add((
        math.log(ratio),
        math.min(a.weight, b.weight),
      ));
    }
  }
  return {
    for (final MapEntry(key: bin, value: logs) in ratios.entries)
      if (logs.length >= params.minLearnPairs)
        (pattern.id, bin): math.exp(_mode(logs, params)),
  };
}

/// The densest point of weighted [logs] (a Gaussian kernel of
/// [LiveParams.learnBandwidth]) on a grid across the factor range.
double _mode(List<(double, double)> logs, LiveParams params) {
  const steps = 160;
  final lo = math.log(params.minFactor);
  final hi = math.log(params.maxFactor);
  final h = params.learnBandwidth;
  var best = 0.0;
  var bestDensity = -1.0;
  for (var k = 0; k <= steps; k++) {
    final x = lo + (hi - lo) * k / steps;
    var density = 0.0;
    for (final (log, weight) in logs) {
      final z = (x - log) / h;
      density += weight * math.exp(-0.5 * z * z);
    }
    // Ties go to the factor closest to 1: no evidence, no change.
    if (density > bestDensity + 1e-12 ||
        ((density - bestDensity).abs() <= 1e-12 && x.abs() < best.abs())) {
      (best, bestDensity) = (x, density);
    }
  }
  return best;
}
