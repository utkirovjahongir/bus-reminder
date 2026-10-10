import '../domain/planner/notification_ids.dart';
import '../l10n/generated/app_localizations.dart';

/// How exactly Android fires a scheduled notification (docs/SPEC.md §4).
enum ScheduleMode {
  exactAllowWhileIdle,

  /// `setAlarmClock`: the most reliable on aggressive phones, but shows the
  /// alarm icon in the status bar.
  alarmClock,

  /// May be late by minutes; used only when exact alarms are not allowed.
  inexactAllowWhileIdle;

  bool get isExact => this != inexactAllowWhileIdle;

  /// Without the exact-alarm permission an exact mode would fail, so the
  /// reminder is scheduled inexactly instead of not at all.
  ScheduleMode allowedWhen({required bool canScheduleExact}) =>
      isExact && !canScheduleExact ? inexactAllowWhileIdle : this;
}

/// Android notification channels. A channel's sound is fixed once created,
/// so the Sound setting switches between a pair (docs/SPEC.md §4).
enum ReminderChannel {
  remind('remind', sound: true),
  remindSilent('remind_silent', sound: false),
  leaveNow('leave_now', sound: true),
  leaveNowSilent('leave_now_silent', sound: false),

  /// Test reminders' confirmations and other service messages.
  service('service', sound: true, urgent: false);

  const ReminderChannel(this.id, {required this.sound, this.urgent = true});

  final String id;
  final bool sound;

  /// High importance: heads-up on the screen.
  final bool urgent;

  static ReminderChannel forKind(
    NotificationKind kind, {
    required bool sound,
  }) => switch (kind) {
    NotificationKind.remind => sound ? remind : remindSilent,
    NotificationKind.leaveNow => sound ? leaveNow : leaveNowSilent,
  };
}

/// Ids of the buttons on a reminder (design 04).
abstract final class NotificationButtons {
  /// Chiqdim.
  static const left = 'left';

  /// Keyingi avtobus.
  static const nextBus = 'next_bus';
}

final class NotificationButton {
  const NotificationButton(this.id, this.label);

  final String id;
  final String label;
}

/// One notification to post or schedule; no plugin types.
final class NotificationRequest {
  const NotificationRequest({
    required this.id,
    required this.fireAt,
    required this.channel,
    required this.title,
    required this.body,
    this.payload,
    this.buttons = const [],
    this.expiresAt,
  });

  final int id;

  /// UTC.
  final DateTime fireAt;
  final ReminderChannel channel;
  final String title;
  final String body;
  final String? payload;
  final List<NotificationButton> buttons;

  /// The notification removes itself then (the bus has come).
  final DateTime? expiresAt;

  NotificationRequest withPayload(String payload) => NotificationRequest(
    id: id,
    fireAt: fireAt,
    channel: channel,
    title: title,
    body: body,
    payload: payload,
    buttons: buttons,
    expiresAt: expiresAt,
  );
}

final class PendingNotification {
  const PendingNotification({
    required this.id,
    this.title,
    this.body,
    this.payload,
  });

  final int id;
  final String? title;
  final String? body;
  final String? payload;
}

/// A tap on a notification ([buttonId] null) or on one of its buttons.
final class NotificationEvent {
  const NotificationEvent({required this.id, this.buttonId, this.payload});

  final int id;
  final String? buttonId;
  final String? payload;
}

/// The phone's notification system, behind an interface so the scheduler
/// and the responder are tested with a fake.
abstract interface class NotificationGateway {
  /// Schedules [request] in [mode], or inexactly when exact alarms are not
  /// allowed; returns the mode actually used.
  Future<ScheduleMode> schedule(NotificationRequest request, ScheduleMode mode);

  /// Posts [request] now.
  Future<void> show(NotificationRequest request);

  Future<void> cancel(int id);
  Future<void> cancelAll();
  Future<List<PendingNotification>> pending();

  Future<bool> notificationsEnabled();
  Future<bool> canScheduleExact();

  /// Android 13+ asks the user; returns whether notifications are allowed.
  Future<bool> requestNotifications();

  /// Opens the system "Alarms & reminders" page (Android 12+).
  Future<bool> requestExactAlarms();

  /// Channel names follow the app language (Android settings show them).
  Future<void> useLanguage(AppLocalizations l10n);
}
