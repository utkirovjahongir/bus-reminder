import 'dart:ui';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/time/date_text.dart';
import '../domain/model/bus_route.dart';
import '../domain/planner/notification_ids.dart';
import '../l10n/generated/app_localizations.dart';
import 'event_log.dart';
import 'local_notifications_gateway.dart';
import 'notification_gateway.dart';
import 'test_trip.dart';

/// What a tap or a button press does (docs/SPEC.md §4). One class for the
/// app and the background isolate, so both behave the same.
final class NotificationResponder {
  NotificationResponder({
    required this.gateway,
    required this.log,
    required this.l10nFor,
    Clock? clock,
  }) : _clock = clock ?? const Clock();

  final NotificationGateway gateway;
  final EventLog log;

  /// Text in a given language: the background isolate has no app state.
  final AppLocalizations Function(String languageCode) l10nFor;
  final Clock _clock;

  Future<void> handle(
    NotificationEvent event, {
    required bool background,
  }) async {
    final where = background ? 'fon' : 'ilova';
    await log.add('$where: ${event.buttonId ?? 'bosildi'} #${event.id}');

    final test = TestTripPayload.decode(event.payload);
    // Route reminders get their reconcile in Phase 4.
    if (test == null) return;
    final l10n = l10nFor(test.language);

    switch (event.buttonId) {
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

/// Entry point for buttons pressed while the app is closed (and, on Android,
/// for every button that does not open the app). Runs in its own isolate.
@pragma('vm:entry-point')
Future<void> onBackgroundNotificationResponse(NotificationResponse r) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Plugins are not registered in a background isolate until this runs.
  DartPluginRegistrant.ensureInitialized();
  final language = TestTripPayload.decode(r.payload)?.language ?? 'uz';
  final gateway = LocalNotificationsGateway(l10nForCode(language))
    ..initializeTimeZone();
  final responder = NotificationResponder(
    gateway: gateway,
    log: FileEventLog(),
    l10nFor: l10nForCode,
  );
  await responder.handle(
    LocalNotificationsGateway.eventOf(r),
    background: true,
  );
}
