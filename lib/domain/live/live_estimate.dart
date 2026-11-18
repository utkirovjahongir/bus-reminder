import 'chains.dart';
import 'live_params.dart';

/// Where an estimate comes from, best first (docs/SPEC.md §10, Fallback
/// order).
enum EstimateKind {
  /// A bus seen further back on the line, heading here.
  live,

  /// Past days: a bus usually passes here at this time.
  usually,

  /// The last pass plus the usual gap between buses.
  headway,

  /// The time the user entered for the route.
  entered,
}

enum Confidence { low, medium, high }

/// When a bus should reach the user's stop, and how sure that is.
final class LiveEstimate {
  const LiveEstimate({
    required this.kind,
    this.busAt,
    this.sigmaMin = 0,
    this.headwayMin,
    this.confidence = Confidence.low,
    this.sightingCount = 0,
    this.lastSeenAt,
    this.lastSeenIndex,
  });

  final EstimateKind kind;

  /// UTC; null for "every ~[headwayMin] minutes" with no phase.
  final DateTime? busAt;

  /// One standard error, minutes.
  final double sigmaMin;

  /// The gap between buses when known.
  final double? headwayMin;
  final Confidence confidence;
  final int sightingCount;

  /// Live only: the newest sighting of this bus and where it was.
  final DateTime? lastSeenAt;
  final int? lastSeenIndex;

  @override
  String toString() =>
      'LiveEstimate(${kind.name} $busAt ±${sigmaMin.toStringAsFixed(1)} '
      '${confidence.name} n=$sightingCount)';
}

/// When to leave for which bus.
final class LeaveAdvice {
  const LeaveAdvice({required this.estimate, required this.leaveAt});

  final LiveEstimate estimate;
  final DateTime leaveAt;
}

/// The first bus in [upcoming] the user can still catch (docs/SPEC.md
/// §10, Leave advice): leave at ETA − k·σ − walk − buffer, where k shrinks
/// with the headway, because missing a frequent bus costs little.
LeaveAdvice? leaveAdvice(
  List<LiveEstimate> upcoming, {
  required int walkMin,
  required int bufferMin,
  required DateTime now,
  double? headwayMin,
  LiveParams params = const LiveParams(),
}) {
  for (final e in upcoming) {
    final busAt = e.busAt;
    if (busAt == null) continue;
    final k = kFor(headwayMin ?? e.headwayMin, params);
    final leaveAt = plusMinutes(busAt, -(k * e.sigmaMin + walkMin + bufferMin));
    if (!leaveAt.isBefore(now)) {
      return LeaveAdvice(estimate: e, leaveAt: leaveAt);
    }
  }
  return null;
}

double kFor(double? headwayMin, LiveParams params) {
  if (headwayMin == null || headwayMin >= params.longHeadwayMin) {
    return params.kLongHeadway;
  }
  if (headwayMin <= params.shortHeadwayMin) return params.kShortHeadway;
  final t =
      (headwayMin - params.shortHeadwayMin) /
      (params.longHeadwayMin - params.shortHeadwayMin);
  return params.kShortHeadway +
      t * (params.kLongHeadway - params.kShortHeadway);
}
