import 'package:drift/drift.dart';

import '../../domain/model/tap.dart';
import '../db/app_database.dart';
import '../mappers.dart';

/// "Avtobus oʻtdi" and "Chiqdim" presses, kept for crowd data later.
final class TapRepository {
  TapRepository(this._db);

  final AppDatabase _db;

  Future<int> add(Tap tap) => _db.into(_db.taps).insert(tapCompanion(tap));

  /// Oldest first.
  Future<List<Tap>> all() async {
    final rows = await (_db.select(
      _db.taps,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    return [for (final r in rows) r.toDomain()];
  }

  /// "Avtobus oʻtdi" presses on [patternIds] at or after [since], oldest
  /// first: the user's own sightings (docs/SPEC.md §10).
  Future<List<Tap>> busPassedOn(Set<String> patternIds, DateTime since) async {
    if (patternIds.isEmpty) return const [];
    final rows =
        await (_db.select(_db.taps)
              ..where(
                (t) =>
                    t.kind.equalsValue(TapKind.busPassed) &
                    t.patternId.isIn(patternIds) &
                    t.at.isBiggerOrEqualValue(since.toUtc()),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.at)]))
            .get();
    return [for (final r in rows) r.toDomain()];
  }

  /// For Diagnostika's export: one row per tap, times in UTC ISO-8601.
  Future<String> csv() async {
    String cell(Object? v) {
      final text = v?.toString() ?? '';
      return text.contains(RegExp('[",\n]'))
          ? '"${text.replaceAll('"', '""')}"'
          : text;
    }

    final lines = [
      'id,kind,at,route_id,service_date,stop_id,stop_name,bus_number,'
          'scheduled_bus_at,source,pattern_id',
      for (final t in await all())
        [
          t.id,
          t.kind.name,
          t.at.toIso8601String(),
          t.routeId,
          t.serviceDate?.toIso(),
          t.stopId,
          t.stopName,
          t.busNumber,
          t.scheduledBusAt?.toIso8601String(),
          t.source.name,
          t.patternId,
        ].map(cell).join(','),
    ];
    return '${lines.join('\n')}\n';
  }
}
