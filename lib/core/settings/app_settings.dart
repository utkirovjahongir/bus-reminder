import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../di/providers.dart';
import '../l10n/app_language.dart';

/// App-wide settings the UI needs right now. Kept in memory until the drift
/// settings table arrives (docs/PLAN.md, Phase 4; fields in docs/SPEC.md §2).
@immutable
class AppSettings {
  const AppSettings({required this.language, this.onboardingDone = false});

  final AppLanguage language;
  final bool onboardingDone;

  AppSettings copyWith({AppLanguage? language, bool? onboardingDone}) =>
      AppSettings(
        language: language ?? this.language,
        onboardingDone: onboardingDone ?? this.onboardingDone,
      );
}

class AppSettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => AppSettings(
    language: AppLanguage.fromDeviceLanguageCode(
      ref.watch(deviceLanguageCodeProvider),
    ),
  );

  void setLanguage(AppLanguage language) =>
      state = state.copyWith(language: language);

  void completeOnboarding() => state = state.copyWith(onboardingDone: true);
}
