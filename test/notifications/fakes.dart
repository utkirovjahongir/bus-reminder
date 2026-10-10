import 'package:vaqtida/l10n/generated/app_localizations.dart';
import 'package:vaqtida/notifications/event_log.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';

/// Records what would reach Android.
class FakeGateway implements NotificationGateway {
  FakeGateway({this.exactAllowed = true, this.notificationsAllowed = true});

  bool exactAllowed;
  bool notificationsAllowed;
  final scheduled = <int, (NotificationRequest, ScheduleMode)>{};
  final shown = <NotificationRequest>[];
  final cancelled = <int>[];

  @override
  Future<ScheduleMode> schedule(
    NotificationRequest request,
    ScheduleMode mode,
  ) async {
    final used = mode.allowedWhen(canScheduleExact: exactAllowed);
    scheduled[request.id] = (request, used);
    return used;
  }

  @override
  Future<void> show(NotificationRequest request) async => shown.add(request);

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }

  @override
  Future<void> cancelAll() async => scheduled.clear();

  @override
  Future<List<PendingNotification>> pending() async => [
    for (final (r, _) in scheduled.values)
      PendingNotification(
        id: r.id,
        title: r.title,
        body: r.body,
        payload: r.payload,
      ),
  ];

  @override
  Future<bool> notificationsEnabled() async => notificationsAllowed;

  @override
  Future<bool> canScheduleExact() async => exactAllowed;

  /// What the user answers Android's dialog; false = "Don't allow".
  bool grantOnRequest = true;
  int notificationRequests = 0;

  @override
  Future<bool> requestNotifications() async {
    notificationRequests++;
    if (grantOnRequest) notificationsAllowed = true;
    return notificationsAllowed;
  }

  @override
  Future<bool> requestExactAlarms() async => exactAllowed;

  String? languageTitle;

  @override
  Future<void> useLanguage(AppLocalizations l10n) async =>
      languageTitle = l10n.channelRemind;

  /// The sound passed to the last [dropSoundChannelsExcept].
  ReminderSound? keptSound;

  @override
  Future<void> dropSoundChannelsExcept(ReminderSound keep) async =>
      keptSound = keep;
}

class MemoryLog implements EventLog {
  final lines = <String>[];

  @override
  Future<void> add(String event) async => lines.add(event);

  @override
  Future<List<String>> read() async => lines.reversed.toList();

  @override
  Future<void> clear() async => lines.clear();
}
