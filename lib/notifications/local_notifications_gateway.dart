import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/theme/app_colors.dart';
import '../l10n/generated/app_localizations.dart';
import 'notification_gateway.dart';
import 'reminder_content.dart';

/// [NotificationGateway] on flutter_local_notifications (Android).
final class LocalNotificationsGateway implements NotificationGateway {
  LocalNotificationsGateway(
    this._l10n, [
    FlutterLocalNotificationsPlugin? plugin,
  ]) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// res/drawable/ic_stat_vaqtida.xml, kept from R8 by res/raw/keep.xml.
  static const smallIcon = 'ic_stat_vaqtida';

  /// The plugin's error when an exact alarm is not allowed.
  static const _exactNotPermitted = 'exact_alarms_not_permitted';

  final FlutterLocalNotificationsPlugin _plugin;
  AppLocalizations _l10n;
  tz.Location? _tashkent;
  bool _channelsCreated = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Main isolate, once before runApp. Returns the event that launched the
  /// app, if a notification did.
  Future<NotificationEvent?> initialize({
    required void Function(NotificationEvent event) onTap,
    required DidReceiveBackgroundNotificationResponseCallback onBackground,
  }) async {
    initializeTimeZone();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(smallIcon),
      ),
      onDidReceiveNotificationResponse: (r) => onTap(_event(r)),
      onDidReceiveBackgroundNotificationResponse: onBackground,
    );
    await createChannels();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    return launch?.didNotificationLaunchApp == true && response != null
        ? _event(response)
        : null;
  }

  /// Enough for the background isolate: the main isolate did the rest.
  void initializeTimeZone() {
    if (_tashkent != null) return;
    tz_data.initializeTimeZones();
    _tashkent = tz.getLocation('Asia/Tashkent');
  }

  /// Creates the fixed channels, or renames every channel of ours after a
  /// language change (an app sound's pair too, once it exists).
  Future<void> createChannels() async {
    final existing = [
      for (final c
          in await _android?.getNotificationChannels() ??
              const <AndroidNotificationChannel>[])
        ?ReminderChannel.fromId(c.id),
    ];
    for (final channel in {...ReminderChannel.fixed, ...existing}) {
      await _create(channel);
    }
    _channelsCreated = true;
  }

  /// Ids made in this isolate; creating again is harmless but a call each.
  final _made = <String>{};

  Future<void> _ensure(ReminderChannel channel) async {
    if (!_made.contains(channel.id)) await _create(channel);
  }

  Future<void> _create(ReminderChannel channel) async {
    await _android?.createNotificationChannel(
      AndroidNotificationChannel(
        channel.id,
        channelName(channel, _l10n),
        importance: channel.urgent
            ? Importance.high
            : Importance.defaultImportance,
        playSound: channel.playsSound,
        sound: _soundOf(channel),
        enableVibration: channel.playsSound,
      ),
    );
    _made.add(channel.id);
  }

  /// One of the app's sounds (res/raw, kept by keep.xml), or null for the
  /// phone's own.
  static AndroidNotificationSound? _soundOf(ReminderChannel channel) =>
      switch (channel.sound?.raw) {
        final raw? => RawResourceAndroidNotificationSound(raw),
        null => null,
      };

  @override
  Future<void> dropSoundChannelsExcept(ReminderSound keep) async {
    for (final c
        in await _android?.getNotificationChannels() ??
            const <AndroidNotificationChannel>[]) {
      final sound = ReminderChannel.fromId(c.id)?.sound;
      if (sound == null || sound == ReminderSound.phone || sound == keep) {
        continue;
      }
      await _android?.deleteNotificationChannel(channelId: c.id);
      _made.remove(c.id);
    }
  }

  @override
  Future<void> useLanguage(AppLocalizations l10n) async {
    _l10n = l10n;
    if (_channelsCreated) await createChannels();
  }

  @override
  Future<ScheduleMode> schedule(
    NotificationRequest request,
    ScheduleMode mode,
  ) async {
    final allowed = mode.allowedWhen(
      canScheduleExact: await canScheduleExact(),
    );
    try {
      await _zonedSchedule(request, allowed);
      return allowed;
    } on PlatformException catch (e) {
      // The permission can be revoked between the check and the call.
      if (!allowed.isExact || e.code != _exactNotPermitted) rethrow;
      await _zonedSchedule(request, ScheduleMode.inexactAllowWhileIdle);
      return ScheduleMode.inexactAllowWhileIdle;
    }
  }

  Future<void> _zonedSchedule(NotificationRequest r, ScheduleMode mode) async {
    final tashkent = _tashkent;
    if (tashkent == null) {
      throw StateError('initializeTimeZone() was not called');
    }
    await _ensure(r.channel);
    await _plugin.zonedSchedule(
      id: r.id,
      scheduledDate: tz.TZDateTime.from(r.fireAt, tashkent),
      notificationDetails: _details(r, from: r.fireAt),
      androidScheduleMode: switch (mode) {
        ScheduleMode.exactAllowWhileIdle =>
          AndroidScheduleMode.exactAllowWhileIdle,
        ScheduleMode.alarmClock => AndroidScheduleMode.alarmClock,
        ScheduleMode.inexactAllowWhileIdle =>
          AndroidScheduleMode.inexactAllowWhileIdle,
      },
      title: r.title,
      body: r.body,
      payload: r.payload,
    );
  }

  @override
  Future<void> show(NotificationRequest request) async {
    await _ensure(request.channel);
    await _plugin.show(
      id: request.id,
      title: request.title,
      body: request.body,
      notificationDetails: _details(request, from: DateTime.now()),
      payload: request.payload,
    );
  }

  NotificationDetails _details(
    NotificationRequest r, {
    required DateTime from,
  }) {
    final channel = r.channel;
    final lifetime = r.expiresAt?.difference(from).inMilliseconds;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channelName(channel, _l10n),
        icon: smallIcon,
        importance: channel.urgent
            ? Importance.high
            : Importance.defaultImportance,
        priority: channel.urgent ? Priority.high : Priority.defaultPriority,
        playSound: channel.playsSound,
        sound: _soundOf(channel),
        enableVibration: channel.playsSound,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        color: AppColors.signal,
        styleInformation: BigTextStyleInformation(r.body),
        timeoutAfter: lifetime != null && lifetime > 0 ? lifetime : null,
        actions: [
          for (final button in r.buttons)
            AndroidNotificationAction(button.id, button.label),
        ],
      ),
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<List<PendingNotification>> pending() async => [
    for (final p in await _plugin.pendingNotificationRequests())
      PendingNotification(
        id: p.id,
        title: p.title,
        body: p.body,
        payload: p.payload,
      ),
  ];

  @override
  Future<bool> notificationsEnabled() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> canScheduleExact() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  @override
  Future<bool> requestNotifications() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<bool> requestExactAlarms() async =>
      await _android?.requestExactAlarmsPermission() ?? false;

  static NotificationEvent _event(NotificationResponse r) => NotificationEvent(
    id: r.id ?? -1,
    buttonId: r.actionId,
    payload: r.payload,
  );

  /// For the background isolate's raw response.
  static NotificationEvent eventOf(NotificationResponse r) => _event(r);
}
