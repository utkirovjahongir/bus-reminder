import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/di/providers.dart';
import 'core/theme/app_theme.dart';
import 'l10n/generated/app_localizations.dart';

final _theme = buildAppTheme();

class VaqtidaApp extends ConsumerStatefulWidget {
  const VaqtidaApp({super.key});

  @override
  ConsumerState<VaqtidaApp> createState() => _VaqtidaAppState();
}

class _VaqtidaAppState extends ConsumerState<VaqtidaApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back in the app: top reminders up if the last run is old or the
    // exact-alarm permission changed (docs/SPEC.md §5).
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(
        ref.read(reminderSchedulerProvider).reconcileIfStale('resume'),
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(appSettingsProvider.select((s) => s.language));
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: _theme,
      themeMode: ThemeMode.dark,
      locale: Locale(language.name),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
