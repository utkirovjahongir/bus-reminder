import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../core/system/phone_maker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/time/date_text.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/icon_tile.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/step_bar.dart';
import '../../core/widgets/surface_card.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../notifications/test_trip.dart';
import 'permissions_controller.dart';

/// New screen (no design yet): the two settings that keep a phone maker's
/// battery manager from killing reminders, and a one-minute test reminder
/// (docs/TEST-CHECKLIST.md has the same steps).
class BatteryGuideScreen extends ConsumerStatefulWidget {
  const BatteryGuideScreen({super.key});

  @override
  ConsumerState<BatteryGuideScreen> createState() => _BatteryGuideState();
}

class _BatteryGuideState extends ConsumerState<BatteryGuideScreen> {
  String? _testAt;
  String _maker = '';

  @override
  void initState() {
    super.initState();
    ref.read(systemInfoProvider).manufacturer().then((m) {
      if (mounted) setState(() => _maker = _displayName(m));
    }, onError: (Object _) {});
  }

  /// "TECNO" → "Tecno", "samsung" → "Samsung".
  static String _displayName(String m) =>
      m.isEmpty ? m : '${m[0].toUpperCase()}${m.substring(1).toLowerCase()}';

  static List<String> _steps(
    PhoneMaker maker,
    AppLocalizations l10n,
  ) => switch (maker) {
    PhoneMaker.xiaomi => [l10n.batteryXiaomi1, l10n.batteryXiaomi2],
    PhoneMaker.samsung => [l10n.batterySamsung1, l10n.batterySamsung2],
    PhoneMaker.transsion => [l10n.batteryTranssion1, l10n.batteryTranssion2],
    PhoneMaker.huawei => [l10n.batteryHuawei1, l10n.batteryHuawei2],
    PhoneMaker.bbk || PhoneMaker.other => [l10n.batteryBbk1, l10n.batteryBbk2],
  };

  Future<void> _test(AppLocalizations l10n) async {
    final settings = ref.read(appSettingsProvider);
    final remindAt = ref
        .read(clockProvider)
        .now()
        .add(const Duration(minutes: 1));
    await TestTrip.schedule(
      ref.read(notificationGatewayProvider),
      remindAt: remindAt,
      mode: settings.scheduleMode,
      language: settings.language.name,
      l10n: l10n,
      sound: settings.sound ? settings.reminderSound : null,
    );
    await ref
        .read(eventLogProvider)
        .add('ilova: batareya sinovi ${clockTime(remindAt)}');
    setState(() => _testAt = clockTime(remindAt));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final maker =
        ref.watch(permissionsProvider).value?.maker ?? PhoneMaker.other;
    final controller = ref.read(permissionsProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 32),
          children: [
            const StepBar(done: 3),
            const SizedBox(height: 20),
            const Align(
              alignment: Alignment.centerLeft,
              child: IconTile(AppIcons.battery),
            ),
            const SizedBox(height: 16),
            Text(l10n.batteryTitle, style: AppText.title),
            const SizedBox(height: 8),
            Text(
              l10n.batteryLead(_maker),
              style: AppText.bodyMedium.copyWith(
                color: AppColors.textMuted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, step) in _steps(maker, l10n).indexed) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 36,
                          child: Text(
                            '${i + 1}',
                            style: AppText.timeBig.copyWith(
                              fontSize: 20,
                              color: AppColors.signal,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            step,
                            style: AppText.bodyMedium.copyWith(height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(l10n.batteryNote, style: AppText.cardBody),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SecondaryButton(
              label: l10n.batteryOpenSettings,
              onPressed: controller.openAppSettings,
            ),
            const SizedBox(height: 8),
            SecondaryButton(
              label: l10n.batteryTest,
              onPressed: () => _test(l10n),
            ),
            const SizedBox(height: 8),
            Text(
              _testAt == null
                  ? l10n.batteryTestHint
                  : l10n.batteryTestScheduled(_testAt!),
              style: AppText.cardBody,
            ),
            const SizedBox(height: 32),
            PrimaryButton(
              label: l10n.done,
              onPressed: () => finishOnboarding(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}
