import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/di/app_services.dart';
import 'core/di/providers.dart';
import 'core/theme/font_licenses.dart';
import 'data/db/app_database.dart';
import 'data/stops/stops_asset.dart';
import 'notifications/background_entry.dart';
import 'notifications/event_log.dart';
import 'notifications/local_notifications_gateway.dart';
import 'notifications/notification_responder.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  // Draw under transparent system bars; light icons on the dark ground.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  final deviceLanguage =
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final gateway = LocalNotificationsGateway(l10nForCode(deviceLanguage));
  final services = AppServices(
    db: AppDatabase.open(),
    gateway: gateway,
    log: FileEventLog(),
    deviceLanguageCode: deviceLanguage,
  );
  final settings = await services.settings.load(
    deviceLanguageCode: deviceLanguage,
  );
  await gateway.useLanguage(l10nForCode(settings.language.name));

  // The app must open even if a step below fails; the lab shows the log.
  try {
    final launch = await gateway.initialize(
      onTap: (event) =>
          unawaited(services.responder.handle(event, background: false)),
      onBackground: onBackgroundNotificationResponse,
    );
    if (launch != null) {
      await services.responder.handle(launch, background: false);
    }
  } catch (e) {
    unawaited(services.log.add('ilova: bildirishnoma sozlanmadi: $e'));
  }
  try {
    await services.stops.seedIfNewer(
      StopsAsset.parse(await rootBundle.loadString(StopsAsset.path)),
    );
  } catch (e) {
    unawaited(services.log.add('ilova: bekatlar yuklanmadi: $e'));
  }

  runApp(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings),
      ],
      child: const VaqtidaApp(),
    ),
  );
  unawaited(services.scheduler.reconcile('start'));
}
