import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/system/permissions.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/time/date_text.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/section_label.dart';
import '../../core/widgets/surface_card.dart';
import '../../domain/home/home_state.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/model/occurrence.dart';
import '../../domain/time/tashkent.dart';
import '../../l10n/generated/app_localizations.dart';
import '../permissions/permissions_controller.dart';
import '../routes/route_row.dart';
import 'hero_card.dart';
import 'home_controller.dart';

/// 03 Bosh ekran (design 03, SPEC §6).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.invalidate(minuteTickProvider);
        ref.read(permissionsProvider.notifier).refresh();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appSettingsProvider.select((s) => s.language));
    final view = ref.watch(homeViewProvider);
    final controller = ref.read(homeControllerProvider.notifier);

    Future<void> nextBus(Occurrence trip) async {
      final moved = await controller.nextBus(trip);
      _say(
        l10n.nextBusConfirmed(
          moved.route.busNumber,
          clockTime(moved.busAt),
          clockTime(moved.leaveAt),
        ),
      );
    }

    final now = view?.now ?? ref.read(clockProvider).now();
    final greeting = switch (greetingAt(now)) {
      Greeting.morning => l10n.greetingMorning,
      Greeting.day => l10n.greetingDay,
      Greeting.evening => l10n.greetingEvening,
      Greeting.night => l10n.greetingNight,
    };
    final today = Tashkent.dateOf(now);
    final hero = view?.state is HeroTrip ? view!.state as HeroTrip : null;
    final others = <BusRoute>[
      for (final r in view?.routes ?? const <BusRoute>[])
        if (r.id != hero?.occurrence.route.id) r,
    ];

    return Scaffold(
      body: SafeArea(
        child: view == null
            ? const SizedBox.shrink()
            : ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          weekdayAndDate(
                            DateTime(today.year, today.month, today.day),
                            language,
                          ),
                          style: AppText.cardBody,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          greeting,
                          style: AppText.screenTitle.copyWith(
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const _PermissionBanner(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: switch (view.state) {
                      final HeroTrip hero => HeroCard(
                        hero: hero,
                        now: view.now,
                        language: language,
                        onBusPassed: () async {
                          await controller.busPassed(hero.occurrence);
                          _say(l10n.busPassedThanks);
                        },
                        onLeft: () => controller.left(hero.occurrence),
                        onNextBus: () => nextBus(hero.occurrence),
                      ),
                      NothingAhead() => SurfaceCard(
                        child: Text(
                          l10n.nothingAhead,
                          style: AppText.cardTitle,
                        ),
                      ),
                      NoActiveRoutes() when view.routes.isEmpty => _Empty(
                        title: l10n.homeEmptyTitle,
                        body: l10n.homeEmptyBody,
                      ),
                      NoActiveRoutes() => SurfaceCard(
                        child: Text(
                          l10n.nothingAhead,
                          style: AppText.cardTitle,
                        ),
                      ),
                    },
                  ),
                  if (others.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 2),
                      child: SectionLabel(l10n.myRoutes),
                    ),
                    for (final route in others)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: RouteRow(
                          route: route,
                          subtitle:
                              '${recurrenceLabel(route.recurrence, l10n, language)}'
                              ' · ${route.stopName}',
                          trailing: switch (nextLeave(
                            view.of(route),
                            view.now,
                            l10n,
                            language,
                          )) {
                            (final time, final caption) when !route.paused =>
                              LeaveTime(time: time, caption: caption),
                            _ => Text(
                              l10n.pausedCaption,
                              style: AppText.cardBody.copyWith(fontSize: 12),
                            ),
                          },
                          onTap: () =>
                              context.push(AppRoutes.editRoute(route.id)),
                        ),
                      ),
                  ],
                ],
              ),
      ),
      floatingActionButton: _AddRouteButton(
        label: l10n.addRoute,
        onPressed: () => context.push(AppRoutes.newRoute),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.screenTitle),
          const SizedBox(height: 8),
          Text(
            body,
            style: AppText.bodyLarge.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// One banner at a time, most important first (SPEC §6).
class _PermissionBanner extends ConsumerWidget {
  const _PermissionBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final problem = ref.watch(permissionsProvider).value?.topProblem;
    final dismissed = ref.watch(homeControllerProvider);
    final permissions = ref.read(permissionsProvider.notifier);
    if (problem == null ||
        (problem == PermissionProblem.batteryLimited && dismissed)) {
      return const SizedBox.shrink();
    }
    final (text, action, onAction) = switch (problem) {
      PermissionProblem.notificationsOff => (
        l10n.bannerNotifications,
        l10n.bannerTurnOn,
        permissions.requestNotifications,
      ),
      PermissionProblem.exactAlarmsOff => (
        l10n.bannerExact,
        l10n.permAllow,
        permissions.requestExactAlarms,
      ),
      PermissionProblem.batteryLimited => (
        l10n.bannerBattery,
        l10n.bannerSetUp,
        () async => context.push(AppRoutes.battery),
      ),
    };
    final serious = problem != PermissionProblem.batteryLimited;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: serious ? AppColors.alert : AppColors.border,
            width: serious ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            AppIcon(
              serious ? AppIcons.bell : AppIcons.battery,
              size: 20,
              color: serious ? AppColors.alert : AppColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: AppText.bodyMedium.copyWith(fontSize: 14, height: 1.35),
              ),
            ),
            TextButton(
              onPressed: () => onAction(),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.signal,
                minimumSize: const Size(44, 44),
              ),
              child: Text(action),
            ),
            if (!serious)
              IconButton(
                tooltip: l10n.dismiss,
                onPressed: ref
                    .read(homeControllerProvider.notifier)
                    .dismissBatteryBanner,
                icon: const AppIcon(
                  AppIcons.close,
                  size: 18,
                  color: AppColors.textMuted,
                ),
                style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Design 03: 56 high, radius 18, `tile` fill, plus icon and label.
class _AddRouteButton extends StatelessWidget {
  const _AddRouteButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.tile,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppIcon(
                  AppIcons.plus,
                  size: 20,
                  strokeWidth: 2.4,
                  color: AppColors.onLight,
                ),
                const SizedBox(width: 8),
                Text(label, style: AppText.button.copyWith(fontSize: 15)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
