import 'dart:math' as math;

import '../model/route_pattern.dart';
import '../time/local_date.dart';
import '../time/tashkent.dart';
import 'chains.dart';
import 'factor_learner.dart';
import 'live_estimate.dart';
import 'live_params.dart';
import 'time_bin.dart';
import 'travel_model.dart';

/// When the next buses of a pattern reach one of its stops, from
/// sightings (docs/SPEC.md §10). Plain values in and out, so a server can
/// run the same code.
final class LiveEstimator {
  const LiveEstimator([this.params = const LiveParams()]);

  final LiveParams params;

  /// The upcoming buses at [stopIndex] of [pattern] at [now], best kind
  /// first (live, usually, headway, entered), soonest first within it.
  /// [sightings] may hold anything known for the pattern; only those at or
  /// before [now] and within [LiveParams.historyDays] count. [factors]:
  /// learned beforehand (the simulation does), else learned here.
  List<LiveEstimate> upcoming({
    required RoutePattern pattern,
    required int stopIndex,
    required List<Sighting> sightings,
    required DateTime now,
    Map<(String, TimeBin), double>? factors,
    DateTime? enteredBusAt,
    int? intervalMin,
  }) {
    final since = now.subtract(Duration(days: params.historyDays));
    final known = [
      for (final s in sightings)
        if (s.patternId == pattern.id &&
            !s.at.isAfter(now) &&
            s.at.isAfter(since))
          s,
    ];
    final model = TravelModel(
      params,
      factors: factors ?? learnFactors(pattern, known, params),
    );
    final windowStart = plusMinutes(now, -params.windowMin);
    final recent = [
      for (final s in known)
        if (s.at.isAfter(windowStart)) s,
    ];
    final chains = buildChains(pattern, recent, model);

    final live = _live(pattern, stopIndex, chains, model, now);
    if (live.isNotEmpty) return live;

    final usual = _usually(pattern, stopIndex, known, model, now);
    if (usual.isNotEmpty) return usual;

    final headway =
        intervalMin?.toDouble() ??
        _learnedHeadway(pattern, stopIndex, known, model, now);
    if (headway != null) {
      final last = _lastPass(pattern, stopIndex, recent, chains, model, now);
      if (last != null && minutesBetween(last, now) < 2 * headway) {
        final n = math.max(1, (minutesBetween(last, now) / headway).ceil());
        return [
          LiveEstimate(
            kind: EstimateKind.headway,
            busAt: plusMinutes(last, n * headway),
            sigmaMin: 0.5 * headway,
            headwayMin: headway,
          ),
        ];
      }
    }
    if (enteredBusAt != null &&
        !enteredBusAt.isBefore(plusMinutes(now, -params.passedGraceMin))) {
      return [
        LiveEstimate(
          kind: EstimateKind.entered,
          busAt: enteredBusAt,
          headwayMin: headway,
        ),
      ];
    }
    if (headway != null) {
      return [LiveEstimate(kind: EstimateKind.headway, headwayMin: headway)];
    }
    return const [];
  }

  /// Each chain heading to [j]: its sightings' predictions combined by
  /// weight ÷ σ² (docs/SPEC.md §10, ETA).
  List<LiveEstimate> _live(
    RoutePattern pattern,
    int j,
    List<Chain> chains,
    TravelModel model,
    DateTime now,
  ) {
    final out = <LiveEstimate>[];
    for (final c in chains) {
      final last = c.last;
      if (last.index >= j) continue; // passed
      if (minutesBetween(last.at, now) > params.maxAgeMin) continue;
      var precision = 0.0;
      var weighted = 0.0;
      final origin = last.at;
      for (final m in c.sightings) {
        final t = model.minutes(pattern, m.index, j, m.at);
        final sigma = params.sigmaBaseMin + params.sigmaPerMin * t;
        final p = m.weight / (sigma * sigma);
        precision += p;
        weighted += p * minutesBetween(origin, plusMinutes(m.at, t));
      }
      final busAt = plusMinutes(origin, weighted / precision);
      if (busAt.isBefore(plusMinutes(now, -params.passedGraceMin))) continue;
      final age = minutesBetween(last.at, now);
      final weight = c.weight;
      out.add(
        LiveEstimate(
          kind: EstimateKind.live,
          busAt: busAt,
          sigmaMin: math.max(1, 1 / math.sqrt(precision)),
          confidence: weight >= params.highWeight && age < params.highMaxAgeMin
              ? Confidence.high
              : weight >= params.mediumWeight
              ? Confidence.medium
              : Confidence.low,
          sightingCount: c.sightings.length,
          lastSeenAt: last.at,
          lastSeenIndex: last.index,
        ),
      );
    }
    return out..sort((a, b) => a.busAt!.compareTo(b.busAt!));
  }

  /// When buses passed [j] in [sightings]: seen there, or seen upstream
  /// and carried forward (at most [LiveParams.usualMaxProjectMin]).
  List<DateTime> _passes(
    RoutePattern pattern,
    int j,
    List<Sighting> sightings,
    TravelModel model,
  ) => [
    for (final s in sightings)
      if (s.index <= j)
        if (model.minutes(pattern, s.index, j, s.at) case final t
            when t <= params.usualMaxProjectMin)
          plusMinutes(s.at, t),
  ];

  /// "Usually": clusters of past passes by clock time on the same day type
  /// (docs/SPEC.md §10, Fallback order 2).
  List<LiveEstimate> _usually(
    RoutePattern pattern,
    int j,
    List<Sighting> known,
    TravelModel model,
    DateTime now,
  ) {
    final today = Tashkent.dateOf(now);
    final dayType = dayTypeAt(now);
    final points = <(int, LocalDate)>[
      for (final p in _passes(pattern, j, known, model))
        if (dayTypeAt(p) == dayType && Tashkent.dateOf(p) != today)
          (Tashkent.minuteOfDay(p), Tashkent.dateOf(p)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (points.isEmpty) return const [];

    final clusters = <List<(int, LocalDate)>>[
      [points.first],
    ];
    for (final p in points.skip(1)) {
      if (p.$1 - clusters.last.last.$1 <= params.usualClusterMin) {
        clusters.last.add(p);
      } else {
        clusters.add([p]);
      }
    }
    final nowMinute = Tashkent.minuteOfDay(now);
    final out = <LiveEstimate>[];
    for (final (k, c) in clusters.indexed) {
      final days = {for (final p in c) p.$2}.length;
      if (days < params.usualMinDays) continue;
      final lo = c.first.$1;
      final hi = c.last.$1;
      final spread = math.max(1, hi - lo);
      final gapBefore = k == 0 ? 1e9 : lo - clusters[k - 1].last.$1;
      final gapAfter = k == clusters.length - 1
          ? 1e9
          : clusters[k + 1].first.$1 - hi;
      if (math.min(gapBefore, gapAfter) <= 2 * spread) continue;
      final minutes = [for (final p in c) p.$1]..sort();
      final median = minutes[minutes.length ~/ 2];
      if (median < nowMinute - params.passedGraceMin) continue;
      out.add(
        LiveEstimate(
          kind: EstimateKind.usually,
          busAt: Tashkent.at(today, median),
          sigmaMin: math.max(1, spread / 2),
          confidence: days >= 2 * params.usualMinDays
              ? Confidence.medium
              : Confidence.low,
          sightingCount: c.length,
        ),
      );
    }
    return out;
  }

  /// The usual gap between buses at [j] now: the lower quartile of gaps
  /// of at least [LiveParams.minGapMin] between passes on one day in this
  /// bin; sparse taps miss buses, so longer gaps are multiples of it.
  double? _learnedHeadway(
    RoutePattern pattern,
    int j,
    List<Sighting> known,
    TravelModel model,
    DateTime now,
  ) {
    final bin = binAt(now);
    final passes = _passes(pattern, j, known, model)
      ..removeWhere((p) => binAt(p) != bin)
      ..sort();
    final gaps = <double>[];
    for (var k = 0; k + 1 < passes.length; k++) {
      if (Tashkent.dateOf(passes[k]) != Tashkent.dateOf(passes[k + 1])) {
        continue;
      }
      final gap = minutesBetween(passes[k], passes[k + 1]);
      if (gap >= params.minGapMin) gaps.add(gap);
    }
    if (gaps.length < params.minGaps) return null;
    gaps.sort();
    return gaps[gaps.length ~/ 4];
  }

  /// The latest pass at [j] seen today: a sighting there, or a chain's
  /// prediction for [j] that has gone by.
  DateTime? _lastPass(
    RoutePattern pattern,
    int j,
    List<Sighting> recent,
    List<Chain> chains,
    TravelModel model,
    DateTime now,
  ) {
    DateTime? latest;
    void consider(DateTime t) {
      if (t.isAfter(now)) return;
      if (latest == null || t.isAfter(latest!)) latest = t;
    }

    for (final s in recent) {
      if (s.index == j) consider(s.at);
    }
    for (final c in chains) {
      final before = c.sightings.where((s) => s.index < j).lastOrNull;
      if (before != null) {
        consider(
          plusMinutes(
            before.at,
            model.minutes(pattern, before.index, j, before.at),
          ),
        );
      }
    }
    return latest;
  }
}
