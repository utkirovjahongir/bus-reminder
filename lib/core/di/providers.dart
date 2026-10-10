import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../notifications/event_log.dart';
import '../../notifications/notification_gateway.dart';
import '../router/app_router.dart';
import '../settings/app_settings.dart';
import '../system/system_info.dart';

/// The object graph. Repositories and services are plain classes built
/// here; screens read them through these providers.

/// The phone's language, read once; tests override it.
final deviceLanguageCodeProvider = Provider<String>(
  (ref) => PlatformDispatcher.instance.locale.languageCode,
);

final appSettingsProvider =
    NotifierProvider<AppSettingsController, AppSettings>(
      AppSettingsController.new,
    );

final routerProvider = Provider<GoRouter>(buildRouter);

/// Built and initialised in main() before runApp; overridden there.
final notificationGatewayProvider = Provider<NotificationGateway>(
  (ref) => throw UnimplementedError('Overridden in main()'),
);

/// Shared with the background isolate through the same file.
final eventLogProvider = Provider<EventLog>((ref) => FileEventLog());

final systemInfoProvider = Provider<SystemInfo>((ref) => const SystemInfo());
