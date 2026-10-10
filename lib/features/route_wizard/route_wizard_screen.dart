import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/screen_placeholder.dart';
import '../../l10n/generated/app_localizations.dart';

/// 05 → 06 → 07, the add/edit route wizard (Phase 5).
class RouteWizardScreen extends StatelessWidget {
  const RouteWizardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenPlaceholder(
        title: AppLocalizations.of(context).newRouteTitle,
        leading: _BackButton(onPressed: () => context.pop()),
      ),
    );
  }
}

/// Design 05–07: a 44×44 surface square with a chevron.
class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: MaterialLocalizations.of(context).backButtonTooltip,
      button: true,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: const SizedBox.square(
            dimension: 44,
            child: Center(
              child: AppIcon(
                AppIcons.back,
                size: 20,
                strokeWidth: 2.2,
                color: AppColors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
