import 'package:drift/drift.dart';

import '../../domain/model/occurrence.dart';
import '../../domain/time/local_date.dart';
import '../db/app_database.dart';
import '../mappers.dart';

/// Per-trip changes: Chiqdim, Keyingi avtobus, skip (docs/SPEC.md §2).
final class OverrideRepository {
  OverrideRepository(this._db);

  final AppDatabase _db;

  /// Overrides for trips on [from] or later. ISO dates sort as text.
  Future<List<OccurrenceOverride>> since(LocalDate from) async {
    final rows = await (_db.select(
      _db.occurrenceOverrides,
    )..where((o) => o.serviceDate.isBiggerOrEqualValue(from.toIso()))).get();
    return [for (final r in rows) r.toDomain()];
  }

  Stream<List<OccurrenceOverride>> watchSince(LocalDate from) =>
      (_db.select(_db.occurrenceOverrides)
            ..where((o) => o.serviceDate.isBiggerOrEqualValue(from.toIso())))
          .watch()
          .map((rows) => [for (final r in rows) r.toDomain()]);

  Future<OccurrenceOverride?> find(int routeId, LocalDate serviceDate) async =>
      (await (_db.select(_db.occurrenceOverrides)..where(
                (o) =>
                    o.routeId.equals(routeId) &
                    o.serviceDate.equals(serviceDate.toIso()),
              ))
              .getSingleOrNull())
          ?.toDomain();

  /// Inserts or replaces the override of that trip.
  Future<void> save(OccurrenceOverride o) =>
      _db.into(_db.occurrenceOverrides).insertOnConflictUpdate(overrideRow(o));

  /// Reconcile drops what can no longer matter (older than 2 days).
  Future<int> deleteBefore(LocalDate date) => (_db.delete(
    _db.occurrenceOverrides,
  )..where((o) => o.serviceDate.isSmallerThanValue(date.toIso()))).go();
}
