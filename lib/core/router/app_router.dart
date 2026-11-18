import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/diagnostics/notification_lab_screen.dart';
import '../../features/diagnostics/ride_recorder_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/permissions/battery_guide_screen.dart';
import '../../features/permissions/permissions_screen.dart';
import '../../features/route_wizard/route_wizard_screen.dart';
import '../../features/routes/routes_screen.dart';
import '../../features/settings/about_screen.dart';
import '../../features/settings/archive_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/shell/home_shell.dart';
import '../../features/welcome/welcome_screen.dart';
import '../di/providers.dart';

abstract final class AppRoutes {
  static const welcome = '/welcome';
  static const permissions = '/permissions';
  static const battery = '/battery';
  static const home = '/';
  static const routes = '/routes';
  static const newRoute = '/routes/new';
  static const settings = '/settings';
  static const notificationLab = '/settings/lab';
  static const rideRecorder = '/settings/lab/ride';
  static const archive = '/settings/archive';
  static const about = '/settings/about';

  static String editRoute(int id) => '/routes/$id/edit';

  /// Reachable before onboarding is done.
  static const onboarding = {welcome, permissions, battery};
}

final _rootKey = GlobalKey<NavigatorState>();

/// Onboarding (Kirish → Ruxsatlar → battery guide) until it is done, then
/// the three tabs. Ruxsatlar and the battery guide also open later, from a
/// Home banner; Kirish does not. The route wizard covers the tabs.
GoRouter buildRouter(Ref ref) {
  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.home,
    redirect: (context, state) {
      final done = ref.read(appSettingsProvider).onboardingDone;
      final location = state.matchedLocation;
      if (!done && !AppRoutes.onboarding.contains(location)) {
        return AppRoutes.welcome;
      }
      if (done && location == AppRoutes.welcome) return AppRoutes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.welcome,
        builder: (_, _) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.permissions,
        builder: (_, _) => const PermissionsScreen(),
      ),
      GoRoute(
        path: AppRoutes.battery,
        builder: (_, _) => const BatteryGuideScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.routes,
                builder: (_, _) => const RoutesScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootKey,
                    builder: (_, _) => const RouteWizardScreen(),
                  ),
                  GoRoute(
                    path: ':id/edit',
                    parentNavigatorKey: _rootKey,
                    builder: (_, state) => RouteWizardScreen(
                      routeId: int.tryParse(state.pathParameters['id']!) ?? 0,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (_, _) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'lab',
                    parentNavigatorKey: _rootKey,
                    builder: (_, _) => const NotificationLabScreen(),
                    routes: [
                      GoRoute(
                        path: 'ride',
                        parentNavigatorKey: _rootKey,
                        builder: (_, _) => const RideRecorderScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'archive',
                    parentNavigatorKey: _rootKey,
                    builder: (_, _) => const ArchiveScreen(),
                  ),
                  GoRoute(
                    path: 'about',
                    parentNavigatorKey: _rootKey,
                    builder: (_, _) => const AboutScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.listen(
    appSettingsProvider.select((s) => s.onboardingDone),
    (_, _) => router.refresh(),
  );
  ref.onDispose(router.dispose);
  return router;
}
