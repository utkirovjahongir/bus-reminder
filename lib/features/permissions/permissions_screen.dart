import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/screen_placeholder.dart';
import '../../l10n/generated/app_localizations.dart';

/// 02 Ruxsatlar. Skeleton: finishing it ends onboarding; the permission
/// cards land in Phase 5.
class PermissionsScreen extends ConsumerWidget {
  const PermissionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: ScreenPlaceholder(
        title: l10n.permissionsTitle,
        footer: PrimaryButton(
          label: l10n.start,
          onPressed: ref.read(appSettingsProvider.notifier).completeOnboarding,
        ),
      ),
    );
  }
}
