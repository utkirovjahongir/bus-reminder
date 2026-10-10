import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Body of a screen that is not built yet (docs/PLAN.md, Phase 5 replaces
/// each one with the design).
class ScreenPlaceholder extends StatelessWidget {
  const ScreenPlaceholder({
    super.key,
    required this.title,
    this.leading,
    this.footer,
  });

  final String title;
  final Widget? leading;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null) ...[leading!, const SizedBox(height: 16)],
            Text(title, style: AppText.screenTitle),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).comingSoon,
              style: AppText.bodyMedium.copyWith(color: AppColors.textMuted),
            ),
            const Spacer(),
            ?footer,
          ],
        ),
      ),
    );
  }
}
