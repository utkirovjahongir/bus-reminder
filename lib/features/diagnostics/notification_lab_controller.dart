import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/di/providers.dart';
import '../../core/time/date_text.dart';
import '../../domain/planner/notification_ids.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../notifications/notification_gateway.dart';
import '../../notifications/notification_responder.dart';
import '../../notifications/test_trip.dart';

/// What the notification lab shows (docs/PLAN.md, Phase 3; grows into
/// Diagnostika in Phase 5).
@immutable
class NotificationLabState {
  const NotificationLabState({
    this.notificationsOn,
    this.exactAllowed,
    this.batteryUnrestricted,
    this.device = '',
    this.pending = const [],
    this.log = const [],
    this.delayMinutes = 2,
    this.mode = ScheduleMode.exactAllowWhileIdle,
    this.result,
    this.fellBack = false,
  });

  /// Null until the first refresh.
  final bool? notificationsOn;
  final bool? exactAllowed;
  final bool? batteryUnrestricted;
  final String device;
  final List<PendingNotification> pending;
  final List<String> log;
  final int delayMinutes;
  final ScheduleMode mode;

  /// The outcome of the last "Eslatma qoʻyish".
  final String? result;

  /// Android took the trip only inexactly.
  final bool fellBack;

  NotificationLabState copyWith({
    bool? notificationsOn,
    bool? exactAllowed,
    bool? batteryUnrestricted,
    String? device,
    List<PendingNotification>? pending,
    List<String>? log,
    int? delayMinutes,
    ScheduleMode? mode,
    String? result,
    bool? fellBack,
  }) => NotificationLabState(
    notificationsOn: notificationsOn ?? this.notificationsOn,
    exactAllowed: exactAllowed ?? this.exactAllowed,
    batteryUnrestricted: batteryUnrestricted ?? this.batteryUnrestricted,
    device: device ?? this.device,
    pending: pending ?? this.pending,
    log: log ?? this.log,
    delayMinutes: delayMinutes ?? this.delayMinutes,
    mode: mode ?? this.mode,
    result: result ?? this.result,
    fellBack: fellBack ?? this.fellBack,
  );
}

class NotificationLabController extends Notifier<NotificationLabState> {
  static const delays = [1, 2, 5, 15, 60, 120];

  /// Test trips use ids below 1000; route reminders are never touched here.
  static bool isTestId(int id) => id < NotificationIds.firstRouteId;

  @override
  NotificationLabState build() => const NotificationLabState();

  String get _language => ref.read(appSettingsProvider).language.name;

  /// The reminders' own sound, so a test sounds like the real thing.
  ReminderSound? get _sound {
    final s = ref.read(appSettingsProvider);
    return s.sound ? s.reminderSound : null;
  }

  AppLocalizations get _l10n => l10nForCode(_language);

  Future<void> refresh() async {
    final gateway = ref.read(notificationGatewayProvider);
    final system = ref.read(systemInfoProvider);
    final device = state.device.isEmpty ? await system.summary() : state.device;
    state = state.copyWith(
      notificationsOn: await gateway.notificationsEnabled(),
      exactAllowed: await gateway.canScheduleExact(),
      batteryUnrestricted: await system.batteryUnrestricted(),
      device: device,
      pending: await gateway.pending(),
      log: await ref.read(eventLogProvider).read(),
    );
  }

  Future<void> requestNotifications() async {
    await ref.read(notificationGatewayProvider).requestNotifications();
    await refresh();
  }

  /// Opens a system page; [refresh] runs again when the app resumes.
  Future<void> requestExactAlarms() =>
      ref.read(notificationGatewayProvider).requestExactAlarms();

  Future<void> openAppSettings() =>
      ref.read(systemInfoProvider).openAppSettingsPage();

  void setDelay(int minutes) => state = state.copyWith(delayMinutes: minutes);

  void setMode(ScheduleMode mode) => state = state.copyWith(mode: mode);

  Future<void> scheduleTrip() async {
    final remindAt = ref
        .read(clockProvider)
        .now()
        .add(Duration(minutes: state.delayMinutes));
    final used = await TestTrip.schedule(
      ref.read(notificationGatewayProvider),
      remindAt: remindAt,
      mode: state.mode,
      language: _language,
      l10n: _l10n,
      sound: _sound,
    );
    await ref
        .read(eventLogProvider)
        .add('ilova: sinov ${clockTime(remindAt)} (${used.name})');
    state = state.copyWith(
      result: _l10n.labScheduled(clockTime(remindAt), used.name),
      fellBack: used != state.mode,
    );
    await refresh();
  }

  Future<void> cancelTestTrips() async {
    final gateway = ref.read(notificationGatewayProvider);
    for (final p in await gateway.pending()) {
      if (isTestId(p.id)) await gateway.cancel(p.id);
    }
    await ref.read(eventLogProvider).add('ilova: sinovlar bekor qilindi');
    await refresh();
  }

  /// Plain text for Telegram: phone, permissions, pending, log.
  String report() {
    final l10n = _l10n;
    String yesNo(bool? v) => v == true ? l10n.labGranted : l10n.labMissing;
    return [
      'Vaqtida · ${l10n.labTitle}',
      state.device,
      '${l10n.labNotifications}: ${yesNo(state.notificationsOn)}',
      '${l10n.labExactAlarms}: ${yesNo(state.exactAllowed)}',
      '${l10n.labBattery}: ${state.batteryUnrestricted == true ? l10n.labBatteryFree : l10n.labBatteryLimited}',
      l10n.labMapOpens(ref.read(appSettingsProvider).mapOpens),
      '',
      '${l10n.labPending}: ${state.pending.length}',
      for (final p in state.pending) '#${p.id} ${p.title ?? ''}',
      '',
      '${l10n.labLog}:',
      ...state.log,
    ].join('\n');
  }

  /// [report] plus the last reconcile and every tap as CSV (the pilot's
  /// crowd-data seed, SPEC §8).
  Future<String> fullReport() async {
    final settings = await ref
        .read(settingsRepositoryProvider)
        .load(deviceLanguageCode: _language);
    final last = settings.lastReconcileAt;
    return [
      report(),
      '',
      'reconcile: ${last == null ? '—' : '${clockTime(last)} '
                '(${settings.lastReconcileReason ?? ''})'}',
      '',
      'taps.csv',
      await ref.read(tapRepositoryProvider).csv(),
    ].join('\n');
  }

  Future<void> shareReport() async {
    await refresh();
    await SharePlus.instance.share(
      ShareParams(
        text: await fullReport(),
        subject: 'Vaqtida: ${_l10n.labTitle}',
      ),
    );
  }
}

final notificationLabProvider =
    NotifierProvider.autoDispose<
      NotificationLabController,
      NotificationLabState
    >(NotificationLabController.new);
