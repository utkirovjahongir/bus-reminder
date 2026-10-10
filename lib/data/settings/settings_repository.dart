import 'package:drift/drift.dart';

import '../../core/l10n/app_language.dart';
import '../../notifications/notification_gateway.dart';
import '../db/app_database.dart';
import 'app_settings.dart';

/// The one settings row (id 1).
final class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$SettingsTable, SettingsRow> get _row =>
      _db.select(_db.settings)..where((s) => s.id.equals(1));

  /// Creates the row on first run, in Russian when the phone is Russian and
  /// in Uzbek otherwise (docs/SPEC.md §2).
  Future<AppSettings> load({required String deviceLanguageCode}) async {
    final existing = await _row.getSingleOrNull();
    if (existing != null) return _toDomain(existing);
    await _db
        .into(_db.settings)
        .insert(
          SettingsCompanion.insert(
            language: AppLanguage.fromDeviceLanguageCode(deviceLanguageCode)
                .name,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    return _toDomain(await _row.getSingle());
  }

  Stream<AppSettings> watch() => _row.watchSingle().map(_toDomain);

  /// Writes what the user can change; reconcile bookkeeping is separate.
  Future<void> save(AppSettings s) =>
      (_db.update(_db.settings)..where((r) => r.id.equals(1))).write(
        SettingsCompanion(
          language: Value(s.language.name),
          defaultBufferMin: Value(s.defaultBufferMin),
          defaultLeadMin: Value(s.defaultLeadMin),
          sound: Value(s.sound),
          secondReminder: Value(s.secondReminder),
          onboardingDone: Value(s.onboardingDone),
          scheduleMode: Value(s.scheduleMode.name),
          phone: Value(s.phone),
          mapNight: Value(s.mapNight),
          locationAsked: Value(s.locationAsked),
          mapOpens: Value(s.mapOpens),
          reminderSound: Value(s.reminderSound.name),
        ),
      );

  Future<void> markReconciled(DateTime at, String reason) =>
      (_db.update(_db.settings)..where((r) => r.id.equals(1))).write(
        SettingsCompanion(
          lastReconcileAt: Value(at.toUtc()),
          lastReconcileReason: Value(reason),
        ),
      );

  Future<int> stopsDataVersion() async =>
      (await _row.getSingleOrNull())?.stopsDataVersion ?? 0;

  Future<void> setStopsDataVersion(int version) =>
      (_db.update(_db.settings)..where((r) => r.id.equals(1))).write(
        SettingsCompanion(stopsDataVersion: Value(version)),
      );

  static AppSettings _toDomain(SettingsRow r) => AppSettings(
    language: AppLanguage.values.asNameMap()[r.language] ?? AppLanguage.uz,
    defaultBufferMin: r.defaultBufferMin,
    defaultLeadMin: r.defaultLeadMin,
    sound: r.sound,
    secondReminder: r.secondReminder,
    onboardingDone: r.onboardingDone,
    scheduleMode:
        ScheduleMode.values.asNameMap()[r.scheduleMode] ??
        ScheduleMode.exactAllowWhileIdle,
    lastReconcileAt: r.lastReconcileAt?.toUtc(),
    lastReconcileReason: r.lastReconcileReason,
    phone: r.phone,
    mapNight: r.mapNight,
    locationAsked: r.locationAsked,
    mapOpens: r.mapOpens,
    reminderSound: ReminderSound.fromName(r.reminderSound),
  );
}
