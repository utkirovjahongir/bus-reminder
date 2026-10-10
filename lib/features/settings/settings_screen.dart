import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/widgets/screen_placeholder.dart';
import '../../core/widgets/secondary_button.dart';
import '../../l10n/generated/app_localizations.dart';

/// 08 Sozlamalar (Phase 5). For now: the way into the notification lab.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: ScreenPlaceholder(
        title: l10n.tabSettings,
        footer: SecondaryButton(
          label: l10n.labOpen,
          onPressed: () => context.push(AppRoutes.notificationLab),
        ),
      ),
    );
  }
}
