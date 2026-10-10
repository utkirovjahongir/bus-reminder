import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/di/app_services.dart';
import '../data/db/app_database.dart';
import 'event_log.dart';
import 'local_notifications_gateway.dart';
import 'notification_responder.dart';

/// Buttons pressed on a notification run here, in their own isolate, even
/// with the app closed (on Android every button that does not open the
/// app). The database is shared with the app's isolate when it is running.
@pragma('vm:entry-point')
Future<void> onBackgroundNotificationResponse(NotificationResponse r) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Plugins are not registered in a background isolate until this runs.
  DartPluginRegistrant.ensureInitialized();
  final db = AppDatabase.open();
  try {
    final services = AppServices(
      db: db,
      gateway: LocalNotificationsGateway(l10nForCode('uz'))
        ..initializeTimeZone(),
      log: FileEventLog(),
      deviceLanguageCode: 'uz',
    );
    final settings = await services.settings.load(deviceLanguageCode: 'uz');
    await services.gateway.useLanguage(l10nForCode(settings.language.name));
    await services.responder.handle(
      LocalNotificationsGateway.eventOf(r),
      background: true,
    );
  } finally {
    await db.close();
  }
}
