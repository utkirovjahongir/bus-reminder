import '../core/text/stop_phrase.dart';
import '../core/time/date_text.dart';
import '../domain/model/occurrence.dart';
import '../domain/planner/notification_ids.dart';
import '../l10n/generated/app_localizations.dart';
import 'notification_gateway.dart';

/// The text of a trip reminder (docs/SPEC.md §4), in the app's language.
({String title, String body}) reminderText(
  NotificationKind kind,
  Occurrence trip,
  AppLocalizations l10n,
) {
  final route = trip.route;
  return switch (kind) {
    NotificationKind.remind => (
      title: l10n.notifRemindTitle(route.leadMin),
      body: l10n.notifRemindBody(
        route.busNumber,
        stopForPhrase(l10n, route.stopName),
        clockTime(trip.busAt),
        route.walkMin,
      ),
    ),
    NotificationKind.leaveNow => (
      title: l10n.notifLeaveTitle,
      body: l10n.notifLeaveBody(
        route.busNumber,
        route.walkMin + route.bufferMin,
      ),
    ),
  };
}

/// Everything the gateway needs to schedule one reminder of [trip].
NotificationRequest reminderRequest({
  required int id,
  required NotificationKind kind,
  required Occurrence trip,
  required AppLocalizations l10n,

  /// Null: the silent channel (the Sound switch is off).
  required ReminderSound? sound,
  String? payload,
}) {
  final text = reminderText(kind, trip, l10n);
  return NotificationRequest(
    id: id,
    fireAt: switch (kind) {
      NotificationKind.remind => trip.remindAt,
      NotificationKind.leaveNow => trip.leaveAt,
    },
    channel: ReminderChannel.forKind(kind, sound: sound),
    title: text.title,
    body: text.body,
    payload: payload,
    buttons: kind == NotificationKind.remind
        ? [
            NotificationButton(NotificationButtons.left, l10n.actionLeft),
            NotificationButton(NotificationButtons.nextBus, l10n.actionNextBus),
          ]
        : const [],
    expiresAt: trip.busAt,
  );
}

/// The channel's name in Android settings; a sound's pair is named like
/// the phone-sound pair, as only one pair is kept (docs/SPEC.md §4).
String channelName(ReminderChannel channel, AppLocalizations l10n) =>
    switch ((channel.kind, channel.playsSound)) {
      (NotificationKind.remind, true) => l10n.channelRemind,
      (NotificationKind.remind, false) => l10n.channelRemindSilent,
      (NotificationKind.leaveNow, true) => l10n.channelLeaveNow,
      (NotificationKind.leaveNow, false) => l10n.channelLeaveNowSilent,
      (null, _) => l10n.channelService,
    };
