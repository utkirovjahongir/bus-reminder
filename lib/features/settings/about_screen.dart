import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/di/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/text/uz_phone.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/icon_tile.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/widgets/wizard_top_bar.dart';
import '../../l10n/generated/app_localizations.dart';

final _versionProvider = FutureProvider.autoDispose<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version}+${info.buildNumber}';
});

/// Ilova haqida: what the app keeps, the credits the data and fonts need
/// (SPEC §7: OpenStreetMap), licences, and Diagnostika for pilot reports.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final version = ref.watch(_versionProvider).value;
    final phone = ref.watch(appSettingsProvider.select((s) => s.phone));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            WizardTopBar(
              caption: l10n.tabSettings,
              title: l10n.settingsAbout,
              onBack: () => context.pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  Row(
                    children: [
                      const IconTile(AppIcons.bus, size: 52, iconSize: 28),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.appTitle, style: AppText.title),
                            if (version != null)
                              Text(
                                l10n.aboutVersion(version),
                                style: AppText.cardBody,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.aboutText,
                    style: AppText.bodyMedium.copyWith(height: 1.45),
                  ),
                  if (phone != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.aboutPhone(UzPhone.display(phone)),
                      style: AppText.cardBody,
                    ),
                  ],
                  const SizedBox(height: 16),
                  SurfaceCard(
                    radius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.aboutOsm, style: AppText.cardBody),
                        const SizedBox(height: 8),
                        Text(l10n.aboutFonts, style: AppText.cardBody),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: l10n.aboutLicenses,
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: l10n.appTitle,
                      applicationVersion: version,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => context.push(AppRoutes.notificationLab),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const IconTile(AppIcons.bell, outlined: true),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.aboutDiagnostics,
                                    style: AppText.cardTitle,
                                  ),
                                  Text(
                                    l10n.aboutDiagnosticsHint,
                                    style: AppText.cardBody,
                                  ),
                                ],
                              ),
                            ),
                            const AppIcon(
                              AppIcons.chevron,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
