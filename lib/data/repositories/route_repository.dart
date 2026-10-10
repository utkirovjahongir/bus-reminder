import 'package:drift/drift.dart';

import '../../domain/model/bus_route.dart';
import '../../domain/model/recurrence.dart';
import '../../domain/time/local_date.dart';
import '../db/app_database.dart';
import '../mappers.dart';

/// Saved routes. Callers reconcile reminders after every change
/// (docs/SPEC.md §5).
final class RouteRepository {
  RouteRepository(this._db);

  final AppDatabase _db;

  /// Everything not archived, paused included, oldest first.
  Future<List<BusRoute>> current() async {
    final rows =
        await (_db.select(_db.routes)
              ..where((r) => r.archivedAt.isNull())
              ..orderBy([(r) => OrderingTerm.asc(r.id)]))
            .get();
    return [for (final r in rows) r.toDomain()];
  }

  Stream<List<BusRoute>> watchCurrent() =>
      (_db.select(_db.routes)
            ..where((r) => r.archivedAt.isNull())
            ..orderBy([(r) => OrderingTerm.asc(r.id)]))
          .watch()
          .map((rows) => [for (final r in rows) r.toDomain()]);

  /// One-time routes after their trip, newest first.
  Stream<List<BusRoute>> watchArchived() =>
      (_db.select(_db.routes)
            ..where((r) => r.archivedAt.isNotNull())
            ..orderBy([(r) => OrderingTerm.desc(r.archivedAt)]))
          .watch()
          .map((rows) => [for (final r in rows) r.toDomain()]);

  Future<BusRoute?> byId(int id) async => (await (_db.select(
    _db.routes,
  )..where((r) => r.id.equals(id))).getSingleOrNull())?.toDomain();

  /// Inserts when [route.id] is 0, otherwise updates; returns the id.
  Future<int> save(BusRoute route, {required DateTime now}) async {
    final columns = routeCompanion(route, now: now);
    if (route.id == 0) {
      return _db
          .into(_db.routes)
          .insert(columns.copyWith(createdAt: Value(now.toUtc())));
    }
    await (_db.update(
      _db.routes,
    )..where((r) => r.id.equals(route.id))).write(columns);
    return route.id;
  }

  Future<void> setPaused(int id, bool paused, {required DateTime now}) =>
      (_db.update(_db.routes)..where((r) => r.id.equals(id))).write(
        RoutesCompanion(paused: Value(paused), updatedAt: Value(now.toUtc())),
      );

  Future<void> archive(Iterable<int> ids, {required DateTime now}) async {
    if (ids.isEmpty) return;
    await (_db.update(_db.routes)..where((r) => r.id.isIn(ids))).write(
      RoutesCompanion(
        archivedAt: Value(now.toUtc()),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }

  /// Brings a one-time route back from the archive for a new date
  /// ("kerak boʻlsa qayta yoqasiz", design 07).
  Future<void> restore(int id, LocalDate date, {required DateTime now}) =>
      (_db.update(_db.routes)..where((r) => r.id.equals(id))).write(
        RoutesCompanion(
          recurrence: Value(RecurrenceCodec.encode(Once(date))),
          archivedAt: const Value(null),
          paused: const Value(false),
          updatedAt: Value(now.toUtc()),
        ),
      );

  /// Its trip overrides go with it; its taps stay.
  Future<void> delete(int id) =>
      (_db.delete(_db.routes)..where((r) => r.id.equals(id))).go();
}
