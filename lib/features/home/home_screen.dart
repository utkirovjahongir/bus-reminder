import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_icon.dart';
import '../../l10n/generated/app_localizations.dart';

/// 03 Bosh ekran. Skeleton: the empty state and "Yoʻnalish qoʻshish"; the
/// hero countdown lands in Phase 5 (docs/SPEC.md §6).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.homeEmptyTitle, style: AppText.screenTitle),
              const SizedBox(height: 8),
              Text(
                l10n.homeEmptyBody,
                style: AppText.bodyLarge.copyWith(color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _AddRouteButton(
        label: l10n.addRoute,
        onPressed: () => context.push(AppRoutes.newRoute),
      ),
    );
  }
}

/// Design 03: 56 high, radius 18, `tile` fill, plus icon and label.
class _AddRouteButton extends StatelessWidget {
  const _AddRouteButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.tile,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppIcon(
                  AppIcons.plus,
                  size: 20,
                  strokeWidth: 2.4,
                  color: AppColors.onLight,
                ),
                const SizedBox(width: 8),
                Text(label, style: AppText.button.copyWith(fontSize: 15)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
