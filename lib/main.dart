import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/di/providers.dart';
import 'core/l10n/app_language.dart';
import 'core/theme/font_licenses.dart';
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

  final language = AppLanguage.fromDeviceLanguageCode(
    WidgetsBinding.instance.platformDispatcher.locale.languageCode,
  );
  final log = FileEventLog();
  final gateway = LocalNotificationsGateway(l10nForCode(language.name));
  final responder = NotificationResponder(
    gateway: gateway,
    log: log,
    l10nFor: l10nForCode,
  );
  try {
    final launch = await gateway.initialize(
      onTap: (event) => unawaited(responder.handle(event, background: false)),
      onBackground: onBackgroundNotificationResponse,
    );
    if (launch != null) {
      await responder.handle(launch, background: false);
    }
  } catch (e) {
    // The app must open even if the notification setup fails; the lab shows
    // the log.
    unawaited(log.add('ilova: bildirishnoma sozlanmadi: $e'));
  }

  runApp(
    ProviderScope(
      overrides: [
        notificationGatewayProvider.overrideWithValue(gateway),
        eventLogProvider.overrideWithValue(log),
      ],
      child: const VaqtidaApp(),
    ),
  );
}
