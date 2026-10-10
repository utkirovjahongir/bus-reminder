import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/time/date_text.dart';
import '../../core/widgets/bus_badge.dart';
import '../../domain/home/home_state.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/model/recurrence.dart';
import '../../domain/time/tashkent.dart';
import '../../l10n/generated/app_localizations.dart';

/// "Har kuni", "Ish kunlari", "Du, Ch, Ju", "Bir marta · 14-oktabr" (or
/// just "Bir marta" when [short]).
String recurrenceLabel(
  Recurrence r,
  AppLocalizations l10n,
  AppLanguage language, {
  bool short = false,
}) => switch (r) {
  Daily() => l10n.modeDaily,
  Weekdays() => l10n.modeWeekdays,
  Custom(:final days) =>
    (days.toList()..sort()).map((d) => weekdayShort(d, language)).join(', '),
  Once() when short => l10n.modeOnce,
  Once(:final date) =>
    '${l10n.modeOnce} · '
        '${dayMonth(DateTime(date.year, date.month, date.day), language)}',
};

/// The list's right column: the next leave time and "chiqish", "ertaga"
/// or the weekday; null when nothing is ahead.
(String, String)? nextLeave(
  HomeState state,
  DateTime now,
  AppLocalizations l10n,
  AppLanguage language,
) {
  if (state is! HeroTrip) return null;
  final leave = state.occurrence.leaveAt;
  final days = Tashkent.dateOf(now).daysUntil(Tashkent.dateOf(leave));
  final caption = switch (days) {
    <= 0 => l10n.leaveCaption,
    1 => l10n.tomorrowShort,
    _ => weekdayShort(Tashkent.dateOf(leave).weekday, language),
  };
  return (clockTime(leave), caption);
}

/// A route in a list (design 03): badge, name, "when · stop", and
/// [trailing] on the right.
class RouteRow extends StatelessWidget {
  const RouteRow({
    super.key,
    required this.route,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    this.onLongPress,
  });

  final BusRoute route;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              BusBadge(
                route.busNumber,
                style: route.recurrence is Once
                    ? BusBadgeStyle.outline
                    : BusBadgeStyle.tile,
                muted: route.paused,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.cardTitle.copyWith(
                        fontSize: 15,
                        color: route.paused
                            ? AppColors.textMuted
                            : AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.cardBody.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// "18:04" over "chiqish" (design 03).
class LeaveTime extends StatelessWidget {
  const LeaveTime({super.key, required this.time, required this.caption});

  final String time;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(time, style: AppText.badge.copyWith(fontSize: 16)),
        const SizedBox(height: 3),
        Text(caption, style: AppText.cardBody.copyWith(fontSize: 12)),
      ],
    );
  }
}
