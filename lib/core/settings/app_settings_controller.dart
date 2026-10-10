import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings/app_settings.dart';
import '../../notifications/notification_gateway.dart';
import '../../notifications/notification_responder.dart';
import '../di/providers.dart';
import '../l10n/app_language.dart';

/// App settings for the UI: synchronous state, written through to the
/// database. Changes that alter reminders reconcile them (docs/SPEC.md §5).
class AppSettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(initialSettingsProvider);

  Future<void> setLanguage(AppLanguage language) async {
    await ref
        .read(notificationGatewayProvider)
        .useLanguage(l10nForCode(language.name));
    await _update(state.copyWith(language: language), reconcile: 'til');
  }

  Future<void> completeOnboarding() =>
      _update(state.copyWith(onboardingDone: true));

  /// The 9 digits after +998, kept on the phone only (no backend yet).
  Future<void> savePhone(String digits) =>
      _update(state.copyWith(phone: digits));

  Future<void> setSound(bool on) =>
      _update(state.copyWith(sound: on), reconcile: 'ovoz');

  /// Moves every pending reminder to the new sound's channels, then deletes
  /// the other app sounds' channels (docs/SPEC.md §4, Sounds).
  Future<void> setReminderSound(ReminderSound sound) async {
    await _update(state.copyWith(reminderSound: sound), reconcile: 'ovoz turi');
    await ref.read(notificationGatewayProvider).dropSoundChannelsExcept(sound);
  }

  Future<void> setSecondReminder(bool on) => _update(
    state.copyWith(secondReminder: on),
    reconcile: 'ikkinchi eslatma',
  );

  /// For new routes only.
  Future<void> setDefaults({int? bufferMin, int? leadMin}) => _update(
    state.copyWith(defaultBufferMin: bufferMin, defaultLeadMin: leadMin),
  );

  Future<void> setScheduleMode(ScheduleMode mode) =>
      _update(state.copyWith(scheduleMode: mode), reconcile: 'rejim');

  /// Day or night stop map; reminders are not affected.
  Future<void> setMapNight(bool night) =>
      _update(state.copyWith(mapNight: night));

  /// Location was asked for once by itself; only the locate button asks
  /// again (docs/SPEC.md §7).
  Future<void> markLocationAsked() =>
      _update(state.copyWith(locationAsked: true));

  /// One more opening of the stop map (pilot metric).
  Future<void> countMapOpen() =>
      _update(state.copyWith(mapOpens: state.mapOpens + 1));

  Future<void> _update(AppSettings next, {String? reconcile}) async {
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
    if (reconcile != null) {
      await ref.read(reminderSchedulerProvider).reconcile(reconcile);
    }
  }
}
