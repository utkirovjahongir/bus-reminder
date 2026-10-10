import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/secondary_button.dart';
import '../../domain/model/bus_route.dart';
import '../../l10n/generated/app_localizations.dart';

/// Asks before a route and its reminders go; true when confirmed.
Future<bool> confirmDeleteRoute(BuildContext context, BusRoute route) async {
  final l10n = AppLocalizations.of(context);
  final yes = await showModalBottomSheet<bool>(
    context: context,
    // Above the tab bar, which would otherwise cover its bottom.
    useRootNavigator: true,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.deleteRouteTitle, style: AppText.title),
            const SizedBox(height: 8),
            Text(
              l10n.deleteRouteBody(route.name),
              style: AppText.bodyMedium.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 20),
            Material(
              color: AppColors.alert,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: () => Navigator.of(context).pop(true),
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 56,
                  child: Center(
                    child: Text(l10n.delete, style: AppText.button),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SecondaryButton(
              label: l10n.cancel,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    ),
  );
  return yes ?? false;
}
