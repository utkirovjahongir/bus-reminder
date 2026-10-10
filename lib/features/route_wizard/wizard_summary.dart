import '../../core/l10n/app_language.dart';
import '../../core/time/date_text.dart';
import '../../domain/arrival/arrival_source.dart';
import '../../domain/model/route_validation.dart';
import '../../domain/planner/occurrences.dart';
import '../../domain/time/tashkent.dart';
import '../../l10n/generated/app_localizations.dart';
import 'route_draft.dart';

/// The sentence in the dashed box of design 07: when we remind and when
/// to leave, and what that means for today (SPEC §3 step 4).
String wizardSummary(
  RouteDraft d,
  AppLocalizations l10n,
  AppLanguage language,
  DateTime now,
) {
  final busTime = d.busTime;
  if (busTime == null) return l10n.summaryNoTime;
  if (d.mode == TripRepeat.custom && d.customDays.isEmpty) {
    return l10n.problemDays;
  }
  if (d.problems(now).contains(RouteProblem.onceInPast)) {
    return l10n.problemOncePast;
  }

  final leaveMin = busTime - d.walkMin - d.bufferMin;
  final remind = clockFromMinutes(leaveMin - d.leadMin);
  final leave = clockFromMinutes(leaveMin);
  final base = switch (d.mode) {
    TripRepeat.once => l10n.summaryOnce(
      dayMonth(
        DateTime(d.onceDate.year, d.onceDate.month, d.onceDate.day),
        language,
      ),
      remind,
      leave,
    ),
    TripRepeat.daily => l10n.summaryDaily(remind, leave),
    TripRepeat.weekdays => l10n.summaryWeekdays(remind, leave),
    TripRepeat.custom => l10n.summaryCustom(
      weekdayList(d.customDays, language),
      remind,
      leave,
    ),
  };

  final trip = occurrenceOn(
    d.toRoute(),
    Tashkent.dateOf(now),
    busTimes: const RouteBusTimes(),
  );
  if (trip == null || trip.remindAt.isAfter(now)) return base;
  if (trip.leaveAt.isAfter(now)) {
    return '$base ${l10n.summaryTodayLeaveOnly(leave)}';
  }
  return '$base ${l10n.summaryTodayPassed}';
}
