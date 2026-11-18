/// A made-up bus line and its riders' taps, to measure the live-arrival
/// formula against the truth (docs/SPEC.md §10, Simulation). Plain Dart and
/// seeded: `test/domain/live/simulation_test.dart` asserts the results,
/// `tool/live/simulate.dart` sweeps the parameters.
library;

import 'dart:math' as math;

import 'package:vaqtida/domain/live/chains.dart';
import 'package:vaqtida/domain/live/factor_learner.dart';
import 'package:vaqtida/domain/live/live_estimate.dart';
import 'package:vaqtida/domain/live/live_estimator.dart';
import 'package:vaqtida/domain/live/live_params.dart';
import 'package:vaqtida/domain/model/route_pattern.dart';
import 'package:vaqtida/domain/time/local_date.dart';
import 'package:vaqtida/domain/time/tashkent.dart';

/// What the made-up world looks like.
final class SimWorld {
  const SimWorld({
    this.stops = 30,
    this.firstBus = 6 * 60,
    this.lastBus = 10 * 60,
    this.minHeadway = 10,
    this.maxHeadway = 15,
    this.peakKmh = 11,
    this.offPeakKmh = 18,
    this.runSigma = 0.15,
    this.segmentSigma = 0.3,
    this.dwellSeconds = 20,
    this.maxUsers = 3,
    this.tapChance = 0.3,
    this.maxDelaySeconds = 45,
    this.unknownShare = 0.2,
    this.unknownJitterMin = 2,
    this.bogusShare = 0.03,
  });

  final int stops;

  /// Minutes after Tashkent midnight.
  final int firstBus;
  final int lastBus;
  final double minHeadway;
  final double maxHeadway;

  /// The true speeds: slower than the formula's prior in the peak, so
  /// learning has something to learn.
  final double peakKmh;
  final double offPeakKmh;

  /// Each run's own speed and each segment's noise (lognormal σ).
  final double runSigma;
  final double segmentSigma;
  final double dwellSeconds;

  /// Riders a day (1..maxUsers), each at one stop.
  final int maxUsers;
  final double tapChance;
  final double maxDelaySeconds;

  /// Taps without location: weight 0.6 and up to ± this many minutes off.
  final double unknownShare;
  final double unknownJitterMin;

  /// Taps of no bus at all.
  final double bogusShare;
}

/// A tap with the bus it really was (-1: bogus).
final class SimTap {
  const SimTap(this.sighting, this.bus);

  final Sighting sighting;
  final int bus;
}

/// One simulated day: when every bus reached every stop, and the taps.
final class SimDay {
  const SimDay(this.date, this.arrivals, this.taps);

  final LocalDate date;

  /// arrivals[bus][stop].
  final List<List<DateTime>> arrivals;
  final List<SimTap> taps;
}

/// What the formula got right and wrong.
final class SimResult {
  SimResult();

  int queries = 0;
  int live = 0;
  int withinSigma = 0;
  int withinTwoSigma = 0;
  int phantom = 0;
  double liveAbsError = 0;

  /// Live estimates of a bus due within [nearMin]: what a user acts on.
  static const nearMin = 30.0;
  int near = 0;
  double nearAbsError = 0;
  double headwayAbsError = 0;
  int headwayCount = 0;

  double get withinSigmaShare => live == 0 ? 0 : withinSigma / live;
  double get withinTwoSigmaShare => live == 0 ? 0 : withinTwoSigma / live;
  double get phantomShare => live == 0 ? 0 : phantom / live;
  double get liveMae =>
      live - phantom == 0 ? 0 : liveAbsError / (live - phantom);
  double get nearMae => near == 0 ? 0 : nearAbsError / near;
  double get headwayMae =>
      headwayCount == 0 ? 0 : headwayAbsError / headwayCount;

  @override
  String toString() =>
      'queries $queries, live ${(100 * live / math.max(1, queries)).round()}%, '
      'within σ ${(100 * withinSigmaShare).round()}%, '
      'within 2σ ${(100 * withinTwoSigmaShare).round()}%, '
      'phantom ${(100 * phantomShare).toStringAsFixed(1)}%, '
      'MAE live ${liveMae.toStringAsFixed(2)} min '
      '(due within 30 min: ${nearMae.toStringAsFixed(2)}) vs headway '
      '${headwayMae.toStringAsFixed(2)} min';
}

final class Simulator {
  Simulator(this.world, {int seed = 1}) : _rnd = math.Random(seed) {
    pattern = RoutePattern(
      id: 'sim',
      ref: '87',
      fromUz: 'A',
      fromRu: 'A',
      toUz: 'B',
      toRu: 'B',
      stopIds: [for (var i = 0; i < world.stops; i++) 's$i'],
      segmentMetres: [
        for (var i = 1; i < world.stops; i++) 300 + _rnd.nextInt(401),
      ],
    );
  }

  final SimWorld world;
  final math.Random _rnd;
  late final RoutePattern pattern;

  double _gauss() {
    final u = 1 - _rnd.nextDouble();
    final v = _rnd.nextDouble();
    return math.sqrt(-2 * math.log(u)) * math.cos(2 * math.pi * v);
  }

  double _between(double a, double b) => a + (b - a) * _rnd.nextDouble();

  /// Weekdays from 2026-09-07 on (a Monday).
  List<SimDay> days(int count) {
    final out = <SimDay>[];
    var date = LocalDate(2026, 9, 7);
    while (out.length < count) {
      if (date.weekday <= 5) out.add(_day(date));
      date = date.addDays(1);
    }
    return out;
  }

  SimDay _day(LocalDate date) {
    final arrivals = <List<DateTime>>[];
    var depart = world.firstBus + _between(0, world.maxHeadway);
    while (depart < world.lastBus) {
      final run = math.exp(world.runSigma * _gauss());
      var t = Tashkent.at(
        date,
        0,
      ).add(Duration(seconds: (depart * 60).round()));
      final times = [t];
      for (final metres in pattern.segmentMetres) {
        final minute = Tashkent.minuteOfDay(t);
        final kmh = minute >= 7 * 60 && minute < 10 * 60
            ? world.peakKmh
            : world.offPeakKmh;
        final noise = math.exp(world.segmentSigma * _gauss());
        final seconds = metres / (kmh / 3.6) * run * noise + world.dwellSeconds;
        t = t.add(Duration(milliseconds: (seconds * 1000).round()));
        times.add(t);
      }
      arrivals.add(times);
      depart += _between(world.minHeadway, world.maxHeadway);
    }

    final taps = <SimTap>[];
    final users = 1 + _rnd.nextInt(world.maxUsers);
    for (var u = 0; u < users; u++) {
      final stop = _rnd.nextInt(world.stops - 1);
      for (final (bus, times) in arrivals.indexed) {
        if (_rnd.nextDouble() >= world.tapChance) continue;
        var at = times[stop].add(
          Duration(
            milliseconds: (_between(0, world.maxDelaySeconds) * 1000).round(),
          ),
        );
        var weight = Sighting.nearWeight;
        if (_rnd.nextDouble() < world.unknownShare) {
          weight = Sighting.unknownWeight;
          at = plusMinutes(at, _between(-1, 1) * world.unknownJitterMin);
        }
        taps.add(SimTap(_sighting(stop, at, weight), bus));
        if (_rnd.nextDouble() < world.bogusShare / (1 - world.bogusShare)) {
          final when = Tashkent.at(date, 0).add(
            Duration(
              seconds:
                  (_between(world.firstBus.toDouble(), world.lastBus + 60.0) *
                          60)
                      .round(),
            ),
          );
          taps.add(
            SimTap(
              _sighting(
                _rnd.nextInt(world.stops - 1),
                when,
                Sighting.unknownWeight,
              ),
              -1,
            ),
          );
        }
      }
    }
    taps.sort((a, b) => a.sighting.at.compareTo(b.sighting.at));
    return SimDay(date, arrivals, taps);
  }

  Sighting _sighting(int stop, DateTime at, double weight) =>
      Sighting(patternId: pattern.id, index: stop, at: at, weight: weight);

  /// Runs the estimator every [everyMin] minutes at [targets] on each day
  /// after the first [warmUp] (which only feed the learned factors).
  SimResult run(
    List<SimDay> days, {
    LiveParams params = const LiveParams(),
    List<int> targets = const [15, 20, 25],
    int everyMin = 2,
    int warmUp = 10,
  }) {
    final estimator = LiveEstimator(params);
    final result = SimResult();
    final meanHeadway = (world.minHeadway + world.maxHeadway) / 2;
    for (var d = warmUp; d < days.length; d++) {
      final day = days[d];
      final history = [
        for (final past in days.sublist(math.max(0, d - params.historyDays), d))
          for (final t in past.taps) t.sighting,
      ];
      final factors = learnFactors(pattern, history, params);
      for (
        var q = world.firstBus + 40;
        q <= world.lastBus + 30;
        q += everyMin
      ) {
        final now = Tashkent.at(day.date, q);
        final today = [
          for (final t in day.taps)
            if (!t.sighting.at.isAfter(now)) t.sighting,
        ];
        for (final target in targets) {
          result.queries++;
          final next = _nextArrival(day, target, now);
          if (next != null) {
            result.headwayAbsError +=
                (minutesBetween(now, next) - meanHeadway / 2).abs();
            result.headwayCount++;
          }
          final estimates = estimator.upcoming(
            pattern: pattern,
            stopIndex: target,
            sightings: today,
            now: now,
            factors: factors,
          );
          final first = estimates.firstOrNull;
          if (first == null || first.kind != EstimateKind.live) continue;
          result.live++;
          final bus = _busOf(day, first);
          if (bus < 0) {
            result.phantom++;
            continue;
          }
          final truth = day.arrivals[bus][target];
          final error = minutesBetween(truth, first.busAt!).abs();
          result.liveAbsError += error;
          if (minutesBetween(now, first.busAt!) <= SimResult.nearMin) {
            result.near++;
            result.nearAbsError += error;
          }
          if (error <= first.sigmaMin) result.withinSigma++;
          if (error <= 2 * first.sigmaMin) result.withinTwoSigma++;
        }
      }
    }
    return result;
  }

  DateTime? _nextArrival(SimDay day, int stop, DateTime now) {
    DateTime? best;
    for (final times in day.arrivals) {
      final t = times[stop];
      if (t.isBefore(now)) continue;
      if (best == null || t.isBefore(best)) best = t;
    }
    return best;
  }

  /// The bus behind an estimate: the tap nearest its newest sighting.
  int _busOf(SimDay day, LiveEstimate e) {
    SimTap? best;
    var bestGap = double.infinity;
    for (final t in day.taps) {
      if (t.sighting.index != e.lastSeenIndex) continue;
      final gap = minutesBetween(t.sighting.at, e.lastSeenAt!).abs();
      if (gap < bestGap) (best, bestGap) = (t, gap);
    }
    return best?.bus ?? -1;
  }
}
