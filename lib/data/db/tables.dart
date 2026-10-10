import 'package:drift/drift.dart';

import '../../domain/model/tap.dart';

/// Schema v1 (docs/SPEC.md §2). Row classes end in `Row`; the app works
/// with the domain types the mappers build from them.

@DataClassName('RouteRow')
class Routes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get stopId => text().nullable()();
  TextColumn get stopName => text()();
  TextColumn get stopTowards => text().nullable()();
  TextColumn get busNumber => text()();

  /// Minutes after Tashkent midnight.
  IntColumn get busTime => integer()();
  IntColumn get walkMin => integer()();
  IntColumn get bufferMin => integer()();
  IntColumn get leadMin => integer()();
  IntColumn get intervalMin => integer().nullable()();

  /// `daily`, `weekdays`, `custom:1,3,5` or `once:2026-10-14`
  /// (data/mappers.dart).
  TextColumn get recurrence => text()();
  BoolColumn get paused => boolean().withDefault(const Constant(false))();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('StopRow')
class Stops extends Table {
  /// Stable across data versions, e.g. `osm:n123456789`.
  TextColumn get id => text()();
  TextColumn get nameUz => text()();
  TextColumn get nameRu => text()();
  TextColumn get towardsUz => text().nullable()();
  TextColumn get towardsRu => text().nullable()();
  RealColumn get lat => real()();
  RealColumn get lng => real()();

  /// Bus numbers, comma-separated.
  TextColumn get buses => text()();

  /// Folded names in both scripts, each word after a space
  /// (data/stops/stop_search.dart).
  TextColumn get searchKey => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('OverrideRow')
class OccurrenceOverrides extends Table {
  IntColumn get routeId =>
      integer().references(Routes, #id, onDelete: KeyAction.cascade)();

  /// `YYYY-MM-DD`, the Tashkent date of the bus.
  TextColumn get serviceDate => text()();
  DateTimeColumn get leftAt => dateTime().nullable()();
  IntColumn get busShiftMin => integer().withDefault(const Constant(0))();
  BoolColumn get skipped => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {routeId, serviceDate};
}

/// No foreign key: taps outlive a deleted route.
@DataClassName('TapRow')
class Taps extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => textEnum<TapKind>()();
  DateTimeColumn get at => dateTime()();
  IntColumn get routeId => integer().nullable()();
  TextColumn get serviceDate => text().nullable()();
  TextColumn get stopId => text().nullable()();
  TextColumn get stopName => text()();
  TextColumn get busNumber => text()();
  DateTimeColumn get scheduledBusAt => dateTime().nullable()();
  TextColumn get source => textEnum<TapSource>()();
}

/// One row, id 1.
@DataClassName('SettingsRow')
class Settings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();

  /// `uz` or `ru`; set on first run from the phone's language.
  TextColumn get language => text()();
  IntColumn get defaultBufferMin => integer().withDefault(const Constant(2))();
  IntColumn get defaultLeadMin => integer().withDefault(const Constant(10))();
  BoolColumn get sound => boolean().withDefault(const Constant(true))();
  BoolColumn get secondReminder =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get onboardingDone =>
      boolean().withDefault(const Constant(false))();

  /// A `ScheduleMode` name; Phase 3's phone tests pick the default.
  TextColumn get scheduleMode =>
      text().withDefault(const Constant('exactAllowWhileIdle'))();
  DateTimeColumn get lastReconcileAt => dateTime().nullable()();
  TextColumn get lastReconcileReason => text().nullable()();

  /// The `dataVersion` of the stops asset last seeded.
  IntColumn get stopsDataVersion => integer().withDefault(const Constant(0))();

  /// Schema v2. The 9 digits after +998, given on Kirish; stays on the
  /// phone until there is a backend. Null: started without signing up.
  TextColumn get phone => text().nullable()();

  /// Schema v3. The stop map in night mode (design 05) or day mode; the
  /// moon/sun button on the map switches it.
  BoolColumn get mapNight => boolean().withDefault(const Constant(true))();

  /// Schema v4. Whether the app has asked for location once by itself (the
  /// map's first opening, or the Ruxsatlar card); after that only the
  /// locate button asks.
  BoolColumn get locationAsked =>
      boolean().withDefault(const Constant(false))();

  /// Schema v5. How many times the stop map was opened, for the pilot (to
  /// compare with the MapKit key's limits); Diagnostika shows it.
  IntColumn get mapOpens => integer().withDefault(const Constant(0))();

  /// Schema v6. A `ReminderSound` name: the phone's own sound or one of the
  /// app's (docs/SPEC.md §4, Sounds).
  TextColumn get reminderSound => text().withDefault(const Constant('phone'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
