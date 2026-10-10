import '../../notifications/notification_gateway.dart';
import 'phone_maker.dart';
import 'system_info.dart';

/// What decides whether reminders arrive on time (docs/SPEC.md §6 banners).
final class PermissionsSnapshot {
  const PermissionsSnapshot({
    required this.notifications,
    required this.exactAlarms,
    required this.batteryUnrestricted,
    required this.maker,
  });

  final bool notifications;
  final bool exactAlarms;
  final bool batteryUnrestricted;
  final PhoneMaker maker;

  /// The one Home banner to show, in priority order: notifications off →
  /// exact alarms off → battery hint; null when all is well.
  PermissionProblem? get topProblem {
    if (!notifications) return PermissionProblem.notificationsOff;
    if (!exactAlarms) return PermissionProblem.exactAlarmsOff;
    if (!batteryUnrestricted && maker.needsBatteryGuide) {
      return PermissionProblem.batteryLimited;
    }
    return null;
  }
}

enum PermissionProblem { notificationsOff, exactAlarmsOff, batteryLimited }

/// Reads the permissions again; call on resume, after a settings page.
final class PermissionService {
  PermissionService({required this.gateway, required this.system});

  final NotificationGateway gateway;
  final SystemInfo system;

  Future<PermissionsSnapshot> check() async => PermissionsSnapshot(
    notifications: await gateway.notificationsEnabled(),
    exactAlarms: await gateway.canScheduleExact(),
    batteryUnrestricted: await system.batteryUnrestricted(),
    maker: PhoneMaker.fromManufacturer(await system.manufacturer()),
  );
}
