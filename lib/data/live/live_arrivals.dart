import '../../domain/live/chains.dart';
import '../../domain/live/crowd_feed.dart';
import '../../domain/live/live_estimate.dart';
import '../../domain/live/live_estimator.dart';
import '../../domain/model/bus_route.dart';
import '../repositories/pattern_repository.dart';

/// Upcoming buses for a saved route (docs/SPEC.md §10): its pattern, the
/// feed's sightings of it, and the estimator. Never moves alarms; Home
/// shows the result once Phase 8 C decides where sightings are shared.
final class LiveArrivals {
  LiveArrivals({
    required this._patterns,
    required this._feed,
    this._estimator = const LiveEstimator(),
  });

  final PatternRepository _patterns;
  final CrowdFeed _feed;
  final LiveEstimator _estimator;

  /// Empty when the route has no pattern (typed stop, a stop both
  /// directions share with no saved choice, or no pattern in the data);
  /// [enteredBusAt] is then all there is, and the caller has it already.
  Future<List<LiveEstimate>> forRoute(
    BusRoute route,
    DateTime now, {
    DateTime? enteredBusAt,
  }) async {
    final stopId = route.stopId;
    if (stopId == null) return const [];
    final pattern = await _patterns.forRoute(route);
    if (pattern == null) return const [];
    final index = pattern.boardingIndexOf(
      await _patterns.currentStopId(stopId),
    );
    if (index == null) return const [];
    final params = _estimator.params;
    final shared = await _feed.recent({
      pattern.id,
    }, now.subtract(Duration(days: params.historyDays)));
    final sightings = <Sighting>[];
    for (final c in shared) {
      final current = CrowdSighting(
        patternId: c.patternId,
        stopId: await _patterns.currentStopId(c.stopId),
        dataVersion: c.dataVersion,
        at: c.at,
        weight: c.weight,
      );
      final s = current.on(pattern);
      if (s != null) sightings.add(s);
    }
    return _estimator.upcoming(
      pattern: pattern,
      stopIndex: index,
      sightings: sightings,
      now: now,
      enteredBusAt: enteredBusAt,
      intervalMin: route.intervalMin,
    );
  }
}
