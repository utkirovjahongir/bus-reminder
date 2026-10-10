import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/system/permissions.dart';

/// The permissions that decide whether reminders arrive, for Ruxsatlar, the
/// battery guide and Home's banners. Screens refresh it on resume.
class PermissionsController extends AsyncNotifier<PermissionsSnapshot> {
  @override
  Future<PermissionsSnapshot> build() =>
      ref.read(permissionServiceProvider).check();

  Future<void> refresh() async {
    state = AsyncData(await ref.read(permissionServiceProvider).check());
  }

  /// The first time, Android's dialog. Once a request has left notifications
  /// off, the app's notification settings: Android asks at most twice, and
  /// never before Android 13 or after the switch was turned off in settings
  /// (docs/SPEC.md §6).
  Future<void> requestNotifications() async {
    if (ref.read(notificationsAskedProvider)) {
      await ref.read(systemInfoProvider).openNotificationSettings();
      return; // the screens refresh on resume
    }
    final granted = await ref
        .read(notificationGatewayProvider)
        .requestNotifications();
    if (!granted) ref.read(notificationsAskedProvider.notifier).asked();
    await refresh();
  }

  /// Opens the system page; the screen refreshes when the user comes back.
  Future<void> requestExactAlarms() =>
      ref.read(notificationGatewayProvider).requestExactAlarms();

  Future<void> openAppSettings() =>
      ref.read(systemInfoProvider).openAppSettingsPage();
}

final permissionsProvider =
    AsyncNotifierProvider<PermissionsController, PermissionsSnapshot>(
      PermissionsController.new,
    );

/// Whether a notification request in this run of the app ended without the
/// permission; from then on the button opens settings.
class NotificationsAsked extends Notifier<bool> {
  @override
  bool build() => false;

  void asked() => state = true;
}

final notificationsAskedProvider = NotifierProvider<NotificationsAsked, bool>(
  NotificationsAsked.new,
);

/// Ends onboarding, or closes the screen when it was opened later (from a
/// Home banner or Settings).
Future<void> finishOnboarding(BuildContext context, WidgetRef ref) async {
  if (ref.read(appSettingsProvider).onboardingDone) {
    if (context.canPop()) context.pop();
    return;
  }
  await ref.read(appSettingsProvider.notifier).completeOnboarding();
  if (context.mounted) context.go(AppRoutes.home);
}

/// Location for the map's "where am I" (optional; Ruxsatlar shows it).
final locationGrantedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.read(systemInfoProvider).locationGranted(),
);
