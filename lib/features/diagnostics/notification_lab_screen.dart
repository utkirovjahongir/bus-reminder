import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/back_square_button.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_label.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../notifications/notification_gateway.dart';
import 'notification_lab_controller.dart';

/// Bildirishnoma sinovi: permissions, a test trip, what is pending and what
/// happened (docs/PLAN.md, Phase 3; docs/TEST-CHECKLIST.md uses it).
class NotificationLabScreen extends ConsumerStatefulWidget {
  const NotificationLabScreen({super.key});

  @override
  ConsumerState<NotificationLabScreen> createState() =>
      _NotificationLabScreenState();
}

class _NotificationLabScreenState extends ConsumerState<NotificationLabScreen> {
  late final AppLifecycleListener _lifecycle;

  NotificationLabController get _controller =>
      ref.read(notificationLabProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Back from a system settings page, or from a button pressed in the
    // notification shade: show the new state.
    _lifecycle = AppLifecycleListener(onResume: _controller.refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(notificationLabProvider);
    final c = _controller;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Row(
              children: [
                BackSquareButton(onPressed: () => context.pop()),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(l10n.labTitle, style: AppText.screenTitle),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SectionLabel(l10n.labPermissions),
            _Card(
              children: [
                _PermissionRow(
                  label: l10n.labNotifications,
                  ok: state.notificationsOn,
                  okText: l10n.labGranted,
                  missingText: l10n.labMissing,
                  action: l10n.labAllow,
                  onAction: c.requestNotifications,
                ),
                _PermissionRow(
                  label: l10n.labExactAlarms,
                  ok: state.exactAllowed,
                  okText: l10n.labGranted,
                  missingText: l10n.labMissing,
                  action: l10n.labAllow,
                  onAction: c.requestExactAlarms,
                ),
                _PermissionRow(
                  label: l10n.labBattery,
                  ok: state.batteryUnrestricted,
                  okText: l10n.labBatteryFree,
                  missingText: l10n.labBatteryLimited,
                  action: l10n.labAppSettings,
                  onAction: c.openAppSettings,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              state.device,
              style: AppText.label.copyWith(fontWeight: FontWeight.w400),
            ),
            // The pilot's MapKit use (docs/SPEC.md §7).
            Text(
              l10n.labMapOpens(
                ref.watch(appSettingsProvider.select((s) => s.mapOpens)),
              ),
              style: AppText.label.copyWith(fontWeight: FontWeight.w400),
            ),
            const SizedBox(height: 24),
            SectionLabel(l10n.labTrip),
            Text(
              l10n.labTripHint,
              style: AppText.bodyMedium.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            Text(l10n.labDelay, style: AppText.label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in NotificationLabController.delays)
                  AppChip(
                    label: l10n.labInMinutes(minutes),
                    selected: state.delayMinutes == minutes,
                    onTap: () => c.setDelay(minutes),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.labMode, style: AppText.label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in ScheduleMode.values)
                  AppChip(
                    label: mode.name,
                    selected: state.mode == mode,
                    onTap: () => c.setMode(mode),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: l10n.labScheduleButton,
              onPressed: c.scheduleTrip,
            ),
            if (state.result case final result?) ...[
              const SizedBox(height: 12),
              Text(result, style: AppText.bodyStrong),
            ],
            if (state.fellBack) ...[
              const SizedBox(height: 4),
              Text(
                l10n.labFellBack,
                style: AppText.bodyMedium.copyWith(color: AppColors.alert),
              ),
            ],
            const SizedBox(height: 24),
            SectionLabel(l10n.labRide),
            Text(
              l10n.labRideHint,
              style: AppText.bodyMedium.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            SecondaryButton(
              label: l10n.labRideStart,
              onPressed: () => context.push(AppRoutes.rideRecorder),
            ),
            const SizedBox(height: 24),
            SectionLabel(l10n.labPending),
            _Card(
              children: [
                if (state.pending.isEmpty) _Muted(l10n.labNone),
                for (final p in state.pending)
                  _Line('#${p.id}  ${p.title ?? ''}'),
              ],
            ),
            const SizedBox(height: 24),
            SectionLabel(l10n.labLog),
            _Card(
              children: [
                if (state.log.isEmpty) _Muted(l10n.labNone),
                for (final line in state.log.take(40)) _Line(line),
              ],
            ),
            const SizedBox(height: 24),
            SecondaryButton(label: l10n.labRefresh, onPressed: c.refresh),
            const SizedBox(height: 8),
            SecondaryButton(
              label: l10n.labCancelAll,
              onPressed: c.cancelTestTrips,
            ),
            const SizedBox(height: 8),
            SecondaryButton(label: l10n.labShare, onPressed: c.shareReport),
          ],
        ),
      ),
    );
  }
}

/// `surface` card, radius 20, 1 px border.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.label,
    required this.ok,
    required this.okText,
    required this.missingText,
    required this.action,
    required this.onAction,
  });

  final String label;
  final bool? ok;
  final String okText;
  final String missingText;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final known = ok != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: AppText.bodyStrong)),
              if (known)
                Text(
                  ok! ? okText : missingText,
                  style: AppText.label.copyWith(
                    color: ok! ? AppColors.tile : AppColors.alert,
                  ),
                ),
            ],
          ),
          if (known && !ok!)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.signal,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 44),
                textStyle: AppText.bodyStrong,
              ),
              child: Text(action),
            ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(text, style: AppText.bodyMedium.copyWith(fontSize: 13)),
    );
  }
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: AppText.bodyMedium.copyWith(color: AppColors.textMuted),
      ),
    );
  }
}
