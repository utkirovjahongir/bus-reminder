import '../model/route_pattern.dart';
import 'live_params.dart';
import 'time_bin.dart';
import 'time_math.dart';

/// How long a bus of a pattern takes between two of its stops
/// (docs/SPEC.md §10, Travel time): road metres ÷ a prior speed for the
/// time of day, times a factor learned from sightings. Segment by segment,
/// so a bus that leaves before 07:00 slows down when the peak starts.
final class TravelModel {
  const TravelModel(this.params, {this.factors = const {}});

  final LiveParams params;

  /// Learned per (pattern id, bin); missing means 1.
  final Map<(String, TimeBin), double> factors;

  /// Minutes from stop [from] to stop [to] of [pattern] for a bus leaving
  /// [from] at [departAt]. 0 when from ≥ to.
  double minutes(RoutePattern pattern, int from, int to, DateTime departAt) =>
      _walk(pattern, from, to, departAt, learned: true);

  /// The same without the learned factors: what learning compares with.
  double priorMinutes(
    RoutePattern pattern,
    int from,
    int to,
    DateTime departAt,
  ) => _walk(pattern, from, to, departAt, learned: false);

  double _walk(
    RoutePattern pattern,
    int from,
    int to,
    DateTime departAt, {
    required bool learned,
  }) {
    var total = 0.0;
    var at = departAt;
    var bin = binAt(at);
    var binEnds = _binEnd(at);
    for (var k = from; k < to; k++) {
      if (!at.isBefore(binEnds)) {
        bin = binAt(at);
        binEnds = _binEnd(at);
      }
      final metresPerMinute = priorKmh(pattern, bin) * 1000 / 60;
      var segment = pattern.segmentMetres[k] / metresPerMinute;
      if (learned) segment *= factors[(pattern.id, bin)] ?? 1;
      total += segment;
      at = plusMinutes(at, segment);
    }
    return total;
  }

  /// When the bin of [at] ends: the next whole hour is close enough, as
  /// every bin edge is on the hour.
  static DateTime _binEnd(DateTime at) {
    final u = at.toUtc();
    return DateTime.utc(u.year, u.month, u.day, u.hour + 1);
  }

  /// The pattern's own speed (metres ÷ OSM trip duration) shaped by the
  /// time of day, or the time of day's prior speed alone.
  double priorKmh(RoutePattern pattern, TimeBin bin) {
    final byTime = switch (bin.period) {
      DayPeriod.morningPeak || DayPeriod.eveningPeak => params.peakKmh,
      DayPeriod.midday => params.middayKmh,
      DayPeriod.early || DayPeriod.late => params.offPeakKmh,
    };
    final duration = pattern.durationMin;
    if (duration == null || duration <= 0) return byTime;
    final own = pattern.totalMetres / 1000 / (duration / 60);
    if (own < params.minPatternKmh || own > params.maxPatternKmh) return byTime;
    return own * byTime / params.middayKmh;
  }

  TravelModel withFactors(Map<(String, TimeBin), double> learned) =>
      TravelModel(params, factors: learned);
}
