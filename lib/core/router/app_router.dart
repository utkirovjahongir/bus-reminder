import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/diagnostics/notification_lab_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/permissions/permissions_screen.dart';
import '../../features/route_wizard/route_wizard_screen.dart';
import '../../features/routes/routes_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/shell/home_shell.dart';
import '../../features/welcome/welcome_screen.dart';
import '../di/providers.dart';

abstract final class AppRoutes {
  static const welcome = '/welcome';
  static const permissions = '/permissions';
  static const home = '/';
  static const routes = '/routes';
  static const newRoute = '/routes/new';
  static const settings = '/settings';
  static const notificationLab = '/settings/lab';
}

final _rootKey = GlobalKey<NavigatorState>();

/// Onboarding (Kirish → Ruxsatlar) until it is done, then the three tabs.
/// The route wizard covers the tabs.
GoRouter buildRouter(Ref ref) {
  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.home,
    redirect: (context, state) {
      final done = ref.read(appSettingsProvider).onboardingDone;
      final onboarding =
          state.matchedLocation == AppRoutes.welcome ||
          state.matchedLocation == AppRoutes.permissions;
      if (!done && !onboarding) return AppRoutes.welcome;
      if (done && onboarding) return AppRoutes.home;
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
