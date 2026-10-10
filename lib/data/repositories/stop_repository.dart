import 'package:drift/drift.dart';

import '../../domain/geo/geo.dart';
import '../../domain/model/stop.dart';
import '../db/app_database.dart';
import '../settings/settings_repository.dart';
import '../stops/stop_search.dart';
import '../stops/stops_asset.dart';

/// The bundled bus stops, searchable offline (docs/SPEC.md §7).
final class StopRepository {
  StopRepository(this._db, this._settings);

  final AppDatabase _db;
  final SettingsRepository _settings;

  /// Loads [asset] when its data version is newer than the stored one.
  /// Stops missing from it are removed; saved routes keep their copies of
  /// the stop name, so nothing breaks. Returns whether it seeded.
  Future<bool> seedIfNewer(StopsAsset asset) async {
    if (asset.dataVersion <= await _settings.stopsDataVersion()) return false;
    await _db.transaction(() async {
      await _db.delete(_db.stops).go();
      await _db.batch((b) {
        b.insertAll(_db.stops, [for (final s in asset.stops) _row(s)]);
      });
      await _settings.setStopsDataVersion(asset.dataVersion);
    });
    return true;
  }

  Future<int> count() => _db.stops.count().getSingle();

  Future<Stop?> byId(String id) async {
    final row = await (_db.select(
      _db.stops,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  /// Stops where every typed word starts a word of the name, in either
  /// language or script; stops with known buses first. Empty query, empty
  /// result.
  Future<List<Stop>> search(String query, {int limit = 30}) async {
    final words = StopSearch.words(query);
    if (words.isEmpty) return const [];
    final select = _db.select(_db.stops)
      ..where((s) {
        Expression<bool> all = const Constant(true);
        for (final word in words) {
          all = all & s.searchKey.like('% $word%');
        }
        return all;
      })
      ..orderBy([
        (s) => OrderingTerm.asc(s.buses.equals('')),
        (s) => OrderingTerm.asc(s.nameUz),
      ])
      ..limit(limit);
    return [for (final r in await select.get()) _toDomain(r)];
  }

  /// Stops inside [box], nearest to its centre first, at most [limit]: the
  /// markers of the map (docs/SPEC.md §7). Longitude is shrunk by the
  /// cosine of Tashkent's latitude so "nearest" means metres.
  Future<List<Stop>> inBox(GeoBox box, {int limit = 150}) async {
    const lngScale = 0.75; // cos 41.3°
    final c = box.centre;
    final select = _db.select(_db.stops)
      ..where(
        (s) =>
            s.lat.isBetweenValues(box.south, box.north) &
            s.lng.isBetweenValues(box.west, box.east),
      )
      ..orderBy([
        (s) {
          final dLat = s.lat - Variable(c.lat);
          final dLng = (s.lng - Variable(c.lng)) * const Constant(lngScale);
          return OrderingTerm.asc(dLat * dLat + dLng * dLng);
        },
      ])
      ..limit(limit);
    return [for (final r in await select.get()) _toDomain(r)];
  }

  static StopsCompanion _row(Stop s) => StopsCompanion.insert(
    id: s.id,
    nameUz: s.nameUz,
    nameRu: s.nameRu,
    towardsUz: Value(s.towardsUz),
    towardsRu: Value(s.towardsRu),
    lat: s.lat,
    lng: s.lng,
    buses: s.buses.join(','),
    searchKey: StopSearch.key([s.nameUz, s.nameRu]),
  );

  static Stop _toDomain(StopRow r) => Stop(
    id: r.id,
    nameUz: r.nameUz,
    nameRu: r.nameRu,
    towardsUz: r.towardsUz,
    towardsRu: r.towardsRu,
    lat: r.lat,
    lng: r.lng,
    buses: r.buses.isEmpty ? const [] : r.buses.split(','),
  );
}
