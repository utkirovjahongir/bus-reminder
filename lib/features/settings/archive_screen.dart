import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/l10n/app_language.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/time/date_text.dart';
import '../../core/widgets/wizard_top_bar.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/time/local_date.dart';
import '../../domain/time/tashkent.dart';
import '../../l10n/generated/app_localizations.dart';
import '../routes/delete_route_sheet.dart';
import '../routes/route_row.dart';
import '../routes/routes_controller.dart';

/// One-time routes after their trip ("kerak boʻlsa qayta yoqasiz", design
/// 07): restore for a new date, or long-press to delete.
class ArchiveScreen extends ConsumerWidget {
  const ArchiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appSettingsProvider.select((s) => s.language));
    final routes = ref.watch(archivedRoutesProvider).value;
    final controller = ref.read(routesControllerProvider.notifier);

    Future<void> restore(BusRoute route) async {
      final date = await _pickDate(context, ref, route, language);
      if (date != null) await controller.restore(route.id, date);
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            WizardTopBar(
              caption: l10n.tabSettings,
              title: l10n.archiveTitle,
              onBack: () => context.pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (routes != null && routes.isEmpty)
                    Text(l10n.archiveEmpty, style: AppText.cardBody),
                  for (final route in routes ?? const <BusRoute>[])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RouteRow(
                        route: route,
                        subtitle:
                            '${recurrenceLabel(route.recurrence, l10n, language)}'
                            ' · ${route.stopName}',
                        trailing: TextButton(
                          onPressed: () => restore(route),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.tile,
                            minimumSize: const Size(44, 44),
                          ),
                          child: Text(l10n.archiveRestore),
                        ),
                        onTap: () => restore(route),
                        onLongPress: () async {
                          if (await confirmDeleteRoute(context, route)) {
                            await controller.delete(route.id);
                          }
                        },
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

  /// The next 7 days; today only while its bus is still ahead.
  Future<LocalDate?> _pickDate(
    BuildContext context,
    WidgetRef ref,
    BusRoute route,
    AppLanguage language,
  ) {
    final l10n = AppLocalizations.of(context);
    final now = ref.read(clockProvider).now();
    final today = Tashkent.dateOf(now);
    final days = [
      for (var i = 0; i < 7; i++)
        if (i > 0 || Tashkent.at(today, route.busTime).isAfter(now))
          today.addDays(i),
    ];
    return showModalBottomSheet<LocalDate>(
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.restoreTitle, style: AppText.cardTitle),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final day in days)
                    Material(
                      color: AppColors.bg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.of(context).pop(day),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Column(
                            children: [
                              Text(
                                day == today
                                    ? l10n.today
                                    : weekdayShort(day.weekday, language),
                                style: AppText.cardBody.copyWith(fontSize: 12),
                              ),
                              Text(
                                dayMonth(
                                  DateTime(day.year, day.month, day.day),
                                  language,
                                ),
                                style: AppText.badge,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
