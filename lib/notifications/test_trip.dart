import 'dart:convert';

import '../domain/model/bus_route.dart';
import '../domain/model/occurrence.dart';
import '../domain/model/recurrence.dart';
import '../domain/planner/notification_ids.dart';
import '../domain/time/tashkent.dart';
import '../l10n/generated/app_localizations.dart';
import 'notification_gateway.dart';
import 'reminder_content.dart';

/// A pretend trip for the notification lab (docs/PLAN.md, Phase 3): real
/// reminder text and buttons, ids below 1000 and a payload of its own, so it
/// never mixes with route reminders.
abstract final class TestTrip {
  /// Short, so "Hozir chiqing" follows two minutes after the first one.
  static const leadMin = 2;
  static const walkMin = 7;
  static const bufferMin = 2;

  /// From the first reminder to the bus.
  static const toBus = Duration(minutes: leadMin + walkMin + bufferMin);

  /// Two ids per trip in 100–899, by the bus minute, so a few test trips can
  /// wait side by side.
  static int idOf(DateTime busAt, NotificationKind kind) =>
      100 + (busAt.millisecondsSinceEpoch ~/ 60000 % 400) * 2 + kind.code;

  static Occurrence occurrence(DateTime busAt, {required String stopName}) {
    final date = Tashkent.dateOf(busAt);
    return Occurrence(
      route: BusRoute(
        id: 0,
        name: stopName,
        stopName: stopName,
        busNumber: '51',
        busTime: Tashkent.minuteOfDay(busAt),
        walkMin: walkMin,
        bufferMin: bufferMin,
        leadMin: leadMin,
        recurrence: Once(date),
      ),
      serviceDate: date,
      busAt: busAt,
    );
  }

  /// Both reminders of the trip whose bus comes at [busAt].
  static List<NotificationRequest> requests({
    required DateTime busAt,
    required ScheduleMode mode,
    required String language,
    required AppLocalizations l10n,
    ReminderSound? sound = ReminderSound.phone,
  }) {
    final trip = occurrence(busAt, stopName: l10n.labTestStop);
    final payload = TestTripPayload(
      busAt: busAt,
      mode: mode,
      language: language,
    ).encode();
    return [
      for (final kind in NotificationKind.values)
        reminderRequest(
          id: idOf(busAt, kind),
          kind: kind,
          trip: trip,
          l10n: l10n,
          sound: sound,
          payload: payload,
        ),
    ];
  }

  /// Schedules a test trip whose first reminder fires at [remindAt]; returns
  /// the mode Android accepted (inexact without the exact-alarm permission).
  static Future<ScheduleMode> schedule(
    NotificationGateway gateway, {
    required DateTime remindAt,
    required ScheduleMode mode,
    required String language,
    required AppLocalizations l10n,
    ReminderSound? sound = ReminderSound.phone,
  }) async {
    var used = mode;
    for (final request in requests(
      busAt: remindAt.add(toBus),
      mode: mode,
      language: language,
      l10n: l10n,
      sound: sound,
    )) {
      used = await gateway.schedule(request, mode);
    }
    return used;
  }
}

/// `{"test":1,"b":"<bus UTC>","m":"<mode>","l":"uz"}`. Carries the language
/// because the background isolate has no app state.
final class TestTripPayload {
  const TestTripPayload({
    required this.busAt,
    required this.mode,
    required this.language,
  });

  final DateTime busAt;
  final ScheduleMode mode;
  final String language;

  String encode() => jsonEncode({
    'test': 1,
    'b': busAt.toUtc().toIso8601String(),
    'm': mode.name,
    'l': language,
  });

  static TestTripPayload? decode(String? raw) {
    if (raw == null) return null;
    try {
      if (jsonDecode(raw) case {
        'test': 1,
        'b': final String bus,
        'm': final String mode,
        'l': final String language,
      }) {
        return TestTripPayload(
          busAt: DateTime.parse(bus).toUtc(),
          mode: ScheduleMode.values.byName(mode),
          language: language,
        );
      }
      return null;
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }
}
