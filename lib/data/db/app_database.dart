import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/model/tap.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Routes, Stops, OccurrenceOverrides, Taps, Settings])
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
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
