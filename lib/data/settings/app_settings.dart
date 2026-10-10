import 'package:flutter/foundation.dart';

import '../../core/l10n/app_language.dart';
import '../../domain/model/bus_route.dart';
import '../../notifications/notification_gateway.dart';

/// The settings row as the app sees it (docs/SPEC.md §2).
@immutable
class AppSettings {
  const AppSettings({
    required this.language,
    this.defaultBufferMin = 2,
    this.defaultLeadMin = 10,
    this.sound = true,
    this.secondReminder = true,
    this.onboardingDone = false,
    this.scheduleMode = ScheduleMode.exactAllowWhileIdle,
    this.lastReconcileAt,
    this.lastReconcileReason,
    this.phone,
    this.mapNight = true,
    this.locationAsked = false,
    this.mapOpens = 0,
    this.reminderSound = ReminderSound.phone,
  });

  final AppLanguage language;

  /// For new routes only; saved routes keep their own values.
  final int defaultBufferMin;
  final int defaultLeadMin;

  /// Picks the sounding or the silent channel pair.
  final bool sound;

  /// "Hozir chiqing" at leave time.
  final bool secondReminder;
  final bool onboardingDone;
  final ScheduleMode scheduleMode;
  final DateTime? lastReconcileAt;
  final String? lastReconcileReason;

  /// The 9 digits after +998 (Kirish), or null without signing up.
  final String? phone;

  /// The stop map at night (design 05) or by day.
  final bool mapNight;

  /// The app asked for location once by itself (docs/SPEC.md §7).
  final bool locationAsked;

  /// Stop map openings so far (pilot metric, docs/SPEC.md §7).
  final int mapOpens;

  /// Both reminders play it while [sound] is on (docs/SPEC.md §4, Sounds).
  final ReminderSound reminderSound;

  AppSettings copyWith({
    AppLanguage? language,
    int? defaultBufferMin,
    int? defaultLeadMin,
    bool? sound,
    bool? secondReminder,
    bool? onboardingDone,
    ScheduleMode? scheduleMode,
    String? phone,
    bool? mapNight,
    bool? locationAsked,
    int? mapOpens,
    ReminderSound? reminderSound,
  }) => AppSettings(
    language: language ?? this.language,
    defaultBufferMin: (defaultBufferMin ?? this.defaultBufferMin).clamp(
      RouteLimits.bufferMin,
      RouteLimits.bufferMax,
    ),
    defaultLeadMin: (defaultLeadMin ?? this.defaultLeadMin).clamp(
      RouteLimits.leadMin,
      RouteLimits.leadMax,
    ),
    sound: sound ?? this.sound,
    secondReminder: secondReminder ?? this.secondReminder,
    onboardingDone: onboardingDone ?? this.onboardingDone,
    scheduleMode: scheduleMode ?? this.scheduleMode,
    phone: phone ?? this.phone,
    mapNight: mapNight ?? this.mapNight,
    locationAsked: locationAsked ?? this.locationAsked,
    mapOpens: mapOpens ?? this.mapOpens,
    reminderSound: reminderSound ?? this.reminderSound,
    lastReconcileAt: lastReconcileAt,
    lastReconcileReason: lastReconcileReason,
  );
}
