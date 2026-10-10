import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/system/permissions.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/icon_tile.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/step_bar.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/widgets/text_link_button.dart';
import '../../l10n/generated/app_localizations.dart';
import '../route_wizard/stop_map/stop_map.dart';
import 'permissions_controller.dart';

/// 02 Ruxsatlar (design 02): notifications and exact alarms, each granted
/// or with its button; refreshed when the user returns from Android's page.
/// Location is an optional third card, shown when the build has the map.
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(ref.read(permissionsProvider.notifier).refresh());
        ref.invalidate(locationGrantedProvider);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _start(PermissionsSnapshot? p) async {
    if (p != null && !p.batteryUnrestricted && p.maker.needsBatteryGuide) {
      await context.push(AppRoutes.battery);
      return;
    }
    await finishOnboarding(context, ref);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = ref.watch(permissionsProvider).value;
    final controller = ref.read(permissionsProvider.notifier);
    final askedBefore = ref.watch(notificationsAskedProvider);
    final missing = p != null && (!p.notifications || !p.exactAlarms);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 32),
          children: [
            const StepBar(done: 2),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.permissionsTitle, style: AppText.title),
                  const SizedBox(height: 8),
                  Text(
                    l10n.permissionsLead,
                    style: AppText.bodyMedium.copyWith(
                      color: AppColors.textMuted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _PermissionCard(
              icon: AppIcons.bell,
              title: l10n.permNotificationsTitle,
              body: l10n.permNotificationsBody,
              granted: p?.notifications,
              grantedText: l10n.permGranted,
              action: askedBefore ? l10n.permOpenSettings : l10n.permAllow,
              note: askedBefore ? l10n.permNotificationsBlocked : null,
              onAction: controller.requestNotifications,
            ),
            const SizedBox(height: 12),
            _PermissionCard(
              icon: AppIcons.alarm,
              title: l10n.permExactTitle,
              body: l10n.permExactBody,
              granted: p?.exactAlarms,
              grantedText: l10n.permGranted,
              action: l10n.permAllow,
              onAction: controller.requestExactAlarms,
            ),
            if (ref.watch(stopMapBuilderProvider) != null) ...[
              const SizedBox(height: 12),
              const _LocationCard(),
            ],
            const SizedBox(height: 32),
            PrimaryButton(label: l10n.start, onPressed: () => _start(p)),
            if (missing) ...[
              const SizedBox(height: 8),
              TextLinkButton(
                label: l10n.later,
                onPressed: () => finishOnboarding(context, ref),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Granted: a `tile` pill. Not yet: a `signal` border and a full-width
/// button (design 02). Unknown (still checking): neither.
class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.granted,
    required this.grantedText,
    required this.action,
    required this.onAction,
    this.note,
  });

  final AppIcons icon;
  final String title;
  final String body;
  final bool? granted;
  final String grantedText;
  final String action;
  final VoidCallback onAction;

  /// Why the button now does something else (shown while [granted] is false).
  final String? note;

  @override
  Widget build(BuildContext context) {
    final needed = granted == false;
    return SurfaceCard(
      highlighted: needed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTile(icon),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.cardTitle),
                    const SizedBox(height: 4),
                    Text(body, style: AppText.cardBody),
                  ],
                ),
              ),
              if (granted == true) ...[
                const SizedBox(width: 8),
                StatusPill(grantedText),
              ],
            ],
          ),
          if (needed) ...[
            if (note case final note?) ...[
              const SizedBox(height: 12),
              Text(
                note,
                style: AppText.cardBody.copyWith(color: AppColors.text),
              ),
            ],
            const SizedBox(height: 14),
            _CardButton(label: action, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

/// The 48-high `signal` button inside a card (radius 14, 15 / 700).
class _CardButton extends StatelessWidget {
  const _CardButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.signal,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Text(label, style: AppText.button.copyWith(fontSize: 15)),
          ),
        ),
      ),
    );
  }
}

/// Optional (design 02): only the map's "where am I" uses it.
class _LocationCard extends ConsumerWidget {
  const _LocationCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final granted = ref.watch(locationGrantedProvider).value;
    return SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconTile(AppIcons.pin, outlined: true),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: l10n.permLocationTitle,
                    style: AppText.cardTitle,
                    children: [
                      TextSpan(
                        text: ' · ${l10n.permOptional}',
                        style: AppText.cardBody.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(l10n.permLocationBody, style: AppText.cardBody),
                if (granted == false)
                  TextButton(
                    onPressed: () async {
                      // Counts as the one time the app asks by itself.
                      await ref
                          .read(appSettingsProvider.notifier)
                          .markLocationAsked();
                      await ref.read(systemInfoProvider).requestLocation();
                      ref.invalidate(locationGrantedProvider);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.tile,
                      padding: EdgeInsets.zero,
                    ),
                    child: Text(l10n.permAllow),
                  ),
              ],
            ),
          ),
          if (granted == true) ...[
            const SizedBox(width: 8),
            StatusPill(l10n.permGranted),
          ],
        ],
      ),
    );
  }
}
