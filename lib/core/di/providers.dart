import 'dart:ui';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/override_repository.dart';
import '../../data/repositories/pattern_repository.dart';
import '../../data/repositories/route_repository.dart';
import '../../data/repositories/stop_repository.dart';
import '../../data/repositories/tap_repository.dart';
import '../../data/settings/app_settings.dart';
import '../../data/settings/settings_repository.dart';
import '../../notifications/event_log.dart';
import '../../notifications/notification_gateway.dart';
import '../../notifications/reminder_scheduler.dart';
import '../../notifications/trip_service.dart';
import '../l10n/app_language.dart';
import '../router/app_router.dart';
import '../settings/app_settings_controller.dart';
import '../system/permissions.dart';
import '../system/system_info.dart';
import 'app_services.dart';

/// The object graph for the UI. The services themselves are plain classes
/// built in [AppServices]; these providers only expose them.

/// Built in main() (and in tests) and overridden there.
final appServicesProvider = Provider<AppServices>(
  (ref) => throw UnimplementedError('Overridden in main()'),
);

/// The phone's language, read once; tests override it.
final deviceLanguageCodeProvider = Provider<String>(
  (ref) => PlatformDispatcher.instance.locale.languageCode,
);

/// The settings row loaded before the first frame; main() overrides it.
final initialSettingsProvider = Provider<AppSettings>(
  (ref) => AppSettings(
    language: AppLanguage.fromDeviceLanguageCode(
      ref.watch(deviceLanguageCodeProvider),
    ),
  ),
);

final appSettingsProvider =
    NotifierProvider<AppSettingsController, AppSettings>(
      AppSettingsController.new,
    );

final routerProvider = Provider<GoRouter>(buildRouter);

final notificationGatewayProvider = Provider<NotificationGateway>(
  (ref) => ref.watch(appServicesProvider).gateway,
);

final eventLogProvider = Provider<EventLog>(
  (ref) => ref.watch(appServicesProvider).log,
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => ref.watch(appServicesProvider).settings,
);

final routeRepositoryProvider = Provider<RouteRepository>(
  (ref) => ref.watch(appServicesProvider).routes,
);

final overrideRepositoryProvider = Provider<OverrideRepository>(
  (ref) => ref.watch(appServicesProvider).overrides,
);

final tapRepositoryProvider = Provider<TapRepository>(
  (ref) => ref.watch(appServicesProvider).taps,
);

final stopRepositoryProvider = Provider<StopRepository>(
  (ref) => ref.watch(appServicesProvider).stops,
);

final patternRepositoryProvider = Provider<PatternRepository>(
  (ref) => ref.watch(appServicesProvider).patterns,
);

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => ref.watch(appServicesProvider).scheduler,
);

final tripServiceProvider = Provider<TripService>(
  (ref) => ref.watch(appServicesProvider).trips,
);

final systemInfoProvider = Provider<SystemInfo>((ref) => const SystemInfo());

final permissionServiceProvider = Provider<PermissionService>(
  (ref) => PermissionService(
    gateway: ref.watch(notificationGatewayProvider),
    system: ref.watch(systemInfoProvider),
  ),
);

/// The UI's clock; tests move it to walk Home through its states.
final clockProvider = Provider<Clock>((ref) => const Clock());
