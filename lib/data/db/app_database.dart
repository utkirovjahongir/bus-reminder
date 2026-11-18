import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/model/tap.dart';
import 'app_database.steps.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Routes,
    Stops,
    OccurrenceOverrides,
    Taps,
    Settings,
    RoutePatterns,
    StopAliases,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// The app's database file. Shared across isolates, so the notification
  /// background isolate talks to the same connection as the app.
  factory AppDatabase.open() => AppDatabase(
    driftDatabase(
      name: 'vaqtida',
      native: const DriftNativeOptions(shareAcrossIsolates: true),
    ),
  );

  /// Every change to a table bumps this and adds a step in [migration]
  /// (`dart run drift_dev make-migrations`; CLAUDE.md: real migrations
  /// from day one).
  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      // v2: the phone number from Kirish.
      from1To2: (m, schema) async {
        await m.addColumn(schema.settings, schema.settings.phone);
      },
      // v3: day or night stop map.
      from2To3: (m, schema) async {
        await m.addColumn(schema.settings, schema.settings.mapNight);
      },
      // v4: location asked once by itself.
      from3To4: (m, schema) async {
        await m.addColumn(schema.settings, schema.settings.locationAsked);
      },
      // v5: map openings counted.
      from4To5: (m, schema) async {
        await m.addColumn(schema.settings, schema.settings.mapOpens);
      },
      // v6: the reminder sound.
      from5To6: (m, schema) async {
        await m.addColumn(schema.settings, schema.settings.reminderSound);
      },
      // v7: route patterns, replaced stop ids, and each route's and tap's
      // pattern (docs/SPEC.md §7, §10).
      from6To7: (m, schema) async {
        await m.createTable(schema.routePatterns);
        await m.createTable(schema.stopAliases);
        await m.addColumn(schema.routes, schema.routes.patternId);
        await m.addColumn(schema.taps, schema.taps.patternId);
      },
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
