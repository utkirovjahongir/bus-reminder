import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_switch.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../domain/model/bus_route.dart';
import '../../l10n/generated/app_localizations.dart';
import '../home/home_controller.dart';
import 'route_row.dart';
import 'routes_controller.dart';

/// Yoʻnalishlar tab (no design yet; built from design 03's rows): every
/// route with its reminders switch; tap to edit, long-press to delete.
class RoutesScreen extends ConsumerWidget {
  const RoutesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appSettingsProvider.select((s) => s.language));
    final routes = ref.watch(currentRoutesProvider).value;
    final controller = ref.read(routesControllerProvider.notifier);

    Future<void> confirmDelete(BusRoute route) async {
      final yes = await showModalBottomSheet<bool>(
        context: context,
        backgroundColor: AppColors.surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.deleteRouteTitle, style: AppText.title),
                const SizedBox(height: 8),
                Text(
                  l10n.deleteRouteBody(route.name),
                  style: AppText.bodyMedium.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 20),
                _DangerButton(
                  label: l10n.delete,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
                const SizedBox(height: 8),
                SecondaryButton(
                  label: l10n.cancel,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
        ),
      );
      if (yes ?? false) await controller.delete(route.id);
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 96),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(l10n.tabRoutes, style: AppText.title),
            ),
            const SizedBox(height: 20),
            if (routes != null && routes.isEmpty) ...[
              Text(l10n.homeEmptyTitle, style: AppText.cardTitle),
              const SizedBox(height: 8),
              Text(l10n.homeEmptyBody, style: AppText.cardBody),
              const SizedBox(height: 20),
              PrimaryButton(
                label: l10n.addRoute,
                onPressed: () => context.push(AppRoutes.newRoute),
              ),
            ],
            for (final route in routes ?? const <BusRoute>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: RouteRow(
                  route: route,
                  subtitle:
                      '${recurrenceLabel(route.recurrence, l10n, language)}'
                      ' · ${route.stopName}',
                  trailing: AppSwitch(
                    value: !route.paused,
                    label: '${l10n.remindersSwitch}: ${route.name}',
                    onChanged: (on) => controller.setPaused(route.id, !on),
                  ),
                  onTap: () => context.push(AppRoutes.editRoute(route.id)),
                  onLongPress: () => confirmDelete(route),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: routes == null || routes.isEmpty
          ? null
          : FloatingActionButton(
              onPressed: () => context.push(AppRoutes.newRoute),
              backgroundColor: AppColors.tile,
              foregroundColor: AppColors.onLight,
              elevation: 0,
              tooltip: l10n.addRoute,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: const AppIcon(
                AppIcons.plus,
                strokeWidth: 2.4,
                color: AppColors.onLight,
              ),
            ),
    );
  }
}

/// A 56-high `alert` button for destructive actions.
class _DangerButton extends StatelessWidget {
  const _DangerButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.alert,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 56,
          child: Center(child: Text(label, style: AppText.button)),
        ),
      ),
    );
  }
}
