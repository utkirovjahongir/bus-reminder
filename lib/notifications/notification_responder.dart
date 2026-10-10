import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../core/time/date_text.dart';
import '../domain/model/bus_route.dart';
import '../domain/model/tap.dart';
import '../domain/planner/notification_ids.dart';
import '../l10n/generated/app_localizations.dart';
import 'event_log.dart';
import 'notification_gateway.dart';
import 'test_trip.dart';
import 'trip_service.dart';

/// What a tap or a button press does (docs/SPEC.md §4). One class for the
/// app and the background isolate, so both behave the same.
final class NotificationResponder {
  NotificationResponder({
    required this.gateway,
    required this.log,
    required this.l10nFor,
    this.trips,
    this.currentLanguage,
    Clock? clock,
  }) : _clock = clock ?? const Clock();

  final NotificationGateway gateway;
  final EventLog log;

  /// Text in a given language: the background isolate has no app state.
  final AppLocalizations Function(String languageCode) l10nFor;

  /// Route reminders; without it they are only logged.
  final TripService? trips;

  /// The app language from settings, for confirmations.
  final Future<String> Function()? currentLanguage;
  final Clock _clock;

  Future<void> handle(
    NotificationEvent event, {
    required bool background,
  }) async {
    final where = background ? 'fon' : 'ilova';
    await log.add('$where: ${event.buttonId ?? 'bosildi'} #${event.id}');

    if (NotificationPayload.decode(event.payload) case final route?) {
      await _route(route, event.buttonId, where);
    } else if (TestTripPayload.decode(event.payload) case final test?) {
      await _testTrip(test, event.buttonId, where);
    }
  }

  Future<void> _route(
    NotificationPayload payload,
    String? button,
    String where,
  ) async {
    final trips = this.trips;
    if (trips == null || button == null) return; // a tap opens the app
    final trip = await trips.trip(payload.routeId, payload.serviceDate);
    if (trip == null) {
      await log.add('$where: #${payload.routeId} yoʻnalish topilmadi');
      return;
    }
    switch (button) {
      case NotificationButtons.left:
        await trips.left(trip, source: TapSource.notification);
      case NotificationButtons.nextBus:
        final moved = await trips.nextBus(trip);
        final l10n = l10nFor(await currentLanguage?.call() ?? 'uz');
        await _confirm(
          l10n.nextBusConfirmed(
            moved.route.busNumber,
            clockTime(moved.busAt),
            clockTime(moved.leaveAt),
          ),
          l10n,
        );
    }
  }

  Future<void> _testTrip(
    TestTripPayload test,
    String? button,
    String where,
  ) async {
    final l10n = l10nFor(test.language);
    switch (button) {
      case NotificationButtons.left:
        await gateway.cancel(
          TestTrip.idOf(test.busAt, NotificationKind.leaveNow),
        );
        await _confirm(l10n.testLeftConfirmed, l10n);
      case NotificationButtons.nextBus:
        await gateway.cancel(
          TestTrip.idOf(test.busAt, NotificationKind.leaveNow),
        );
        final busAt = test.busAt.add(
          const Duration(minutes: RouteLimits.defaultIntervalMin),
        );
        final remindAt = busAt.subtract(TestTrip.toBus);
        final used = await TestTrip.schedule(
          gateway,
          remindAt: remindAt,
          mode: test.mode,
          language: test.language,
          l10n: l10n,
        );
        await log.add(
          '$where: qayta qoʻyildi ${clockTime(remindAt)} (${used.name})',
        );
        await _confirm(l10n.testNextBusConfirmed(clockTime(remindAt)), l10n);
    }
  }

  Future<void> _confirm(String text, AppLocalizations l10n) => gateway.show(
    NotificationRequest(
      id: NotificationIds.testReminder,
      fireAt: _clock.now(),
      channel: ReminderChannel.service,
      title: l10n.appTitle,
      body: text,
    ),
  );
}

AppLocalizations l10nForCode(String code) =>
    lookupAppLocalizations(Locale(code == 'ru' ? 'ru' : 'uz'));
