import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../router/app_router.dart';
import '../settings/app_settings.dart';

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
