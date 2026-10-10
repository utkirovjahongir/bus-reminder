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

/// The sound a reminder plays (docs/SPEC.md §4, Sounds): the phone's own
/// notification sound or one of the app's, `res/raw/reminder_<name>.ogg`
/// (built by `tool/sounds/make_sounds.sh`).
enum ReminderSound {
  phone,
  bell,
  chime,
  beeps,
  harp;

  /// The raw resource name, or null for the phone's own sound.
  String? get raw => this == phone ? null : 'reminder_$name';

  static ReminderSound fromName(String? name) =>
      values.asNameMap()[name] ?? phone;
}

/// An Android notification channel. Android fixes a channel's sound once it
/// exists, so every sound has its own pair (`remind_bell`, `leave_now_bell`)
/// and the Sound switch moves to the silent pair (docs/SPEC.md §4). The
/// phone's own sound keeps the first ids, `remind` and `leave_now`.
final class ReminderChannel {
  const ReminderChannel._(this._base, this.sound, {this.urgent = true});

  /// [sound] null: the silent channel of that kind.
  factory ReminderChannel.forKind(
    NotificationKind kind, {
    required ReminderSound? sound,
  }) => ReminderChannel._(switch (kind) {
    NotificationKind.remind => _remind,
    NotificationKind.leaveNow => _leaveNow,
  }, sound);

  static const _remind = 'remind';
  static const _leaveNow = 'leave_now';
  static const _service = 'service';

  static const remind = ReminderChannel._(_remind, ReminderSound.phone);
  static const remindSilent = ReminderChannel._(_remind, null);
  static const leaveNow = ReminderChannel._(_leaveNow, ReminderSound.phone);
  static const leaveNowSilent = ReminderChannel._(_leaveNow, null);

  /// Test reminders' confirmations and other service messages.
  static const service = ReminderChannel._(
    _service,
    ReminderSound.phone,
    urgent: false,
  );

  /// The channels made on the first run; an app sound's pair is made when it
  /// is first used.
  static const fixed = [
    remind,
    remindSilent,
    leaveNow,
    leaveNowSilent,
    service,
  ];

  final String _base;

  /// Null: silent, no vibration either.
  final ReminderSound? sound;

  /// High importance: heads-up on the screen.
  final bool urgent;

  bool get playsSound => sound != null;

  /// Null for the service channel.
  NotificationKind? get kind => switch (_base) {
    _remind => NotificationKind.remind,
    _leaveNow => NotificationKind.leaveNow,
    _ => null,
  };

  String get id => switch (sound) {
    null => '${_base}_silent',
    ReminderSound.phone => _base,
    final other => '${_base}_${other.name}',
  };

  /// The channel an Android channel id names; null for an id the app does
  /// not know.
  static ReminderChannel? fromId(String id) {
    if (id == _service) return service;
    for (final base in [_leaveNow, _remind]) {
      if (id == base) return ReminderChannel._(base, ReminderSound.phone);
      if (!id.startsWith('${base}_')) continue;
      final rest = id.substring(base.length + 1);
      if (rest == 'silent') return ReminderChannel._(base, null);
      final sound = ReminderSound.values.asNameMap()[rest];
      return sound == null ? null : ReminderChannel._(base, sound);
    }
    return null;
  }

  @override
  bool operator ==(Object other) => other is ReminderChannel && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ReminderChannel($id)';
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

  /// Deletes the channels of app sounds other than [keep], after a sound
  /// change has moved every reminder off them (docs/SPEC.md §4, Sounds).
  Future<void> dropSoundChannelsExcept(ReminderSound keep);
}
