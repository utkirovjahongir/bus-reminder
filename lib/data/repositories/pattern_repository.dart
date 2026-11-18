import 'package:drift/drift.dart';

import '../../domain/model/bus_ref.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/model/route_pattern.dart';
import '../db/app_database.dart';

/// Route patterns from the stops asset (docs/SPEC.md §7, Route patterns).
/// Read-only: [StopRepository.seedIfNewer] writes them with the stops.
final class PatternRepository {
  PatternRepository(this._db);

  final AppDatabase _db;

  Future<int> count() => _db.routePatterns.count().getSingle();

  Future<RoutePattern?> byId(String id) async {
    final row = await (_db.select(
      _db.routePatterns,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  /// Patterns of bus [busNumber] that call at [stopId], in any position.
  Future<List<RoutePattern>> at(String stopId, String busNumber) async {
    final rows =
        await (_db.select(_db.routePatterns)..where(
              (p) =>
                  p.ref.equals(normalizeBusRef(busNumber)) &
                  (const Constant(',') + p.stopIds + const Constant(',')).like(
                    '%,$stopId,%',
                  ),
            ))
            .get();
    return [for (final r in rows) _toDomain(r)];
  }

  /// The directions to offer at [stopId] for [busNumber] (the wizard's
  /// "Qaysi tomonga?").
  Future<List<RoutePattern>> choices(String stopId, String busNumber) async =>
      directionChoices(await at(stopId, busNumber), stopId);

  /// The pattern of [route]: its saved one while the data still has it;
  /// otherwise found again the way the wizard finds it, which also gives
  /// routes saved before patterns existed one. Null when it cannot tell,
  /// e.g. a stop both directions share and no saved choice. Never writes.
  Future<RoutePattern?> forRoute(BusRoute route) async {
    final saved = route.patternId;
    if (saved != null) {
      final p = await byId(saved);
      if (p != null) return p;
    }
    final stopId = route.stopId;
    if (stopId == null) return null;
    final options = await choices(await currentStopId(stopId), route.busNumber);
    if (options.length == 1) return options.single;
    // Two directions: the one the stop itself faces, if that settles it.
    final towards = route.stopTowards;
    final facing = [
      for (final p in options)
        if (p.toUz == towards || p.toRu == towards) p,
    ];
    return facing.length == 1 ? facing.single : null;
  }

  /// [stopId], or its successor when a newer stops version replaced it.
  Future<String> currentStopId(String stopId) async {
    final alias = await (_db.select(
      _db.stopAliases,
    )..where((a) => a.oldId.equals(stopId))).getSingleOrNull();
    return alias?.newId ?? stopId;
  }

  static RoutePattern _toDomain(PatternRow r) => RoutePattern(
    id: r.id,
    ref: r.ref,
    fromUz: r.fromUz,
    fromRu: r.fromRu,
    toUz: r.toUz,
    toRu: r.toRu,
    stopIds: r.stopIds.split(','),
    segmentMetres: [for (final m in r.metres.split(',')) int.parse(m)],
    durationMin: r.durationMin,
  );
}
