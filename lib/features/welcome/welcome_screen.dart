import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/primary_button.dart';
import '../../l10n/generated/app_localizations.dart';

/// 01 Kirish. Skeleton: promise and "Boshlash"; the steps, language switch
/// and the rest of the design land in Phase 5.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.welcomeTitle, style: AppText.hero),
              const SizedBox(height: 16),
              Text(
                l10n.welcomeLead,
                style: AppText.bodyLarge.copyWith(color: AppColors.textMuted),
              ),
              const Spacer(),
              PrimaryButton(
                label: l10n.start,
                onPressed: () => context.push(AppRoutes.permissions),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
