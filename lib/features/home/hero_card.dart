import 'package:flutter/material.dart';

import '../../core/l10n/app_language.dart';
import '../../core/text/stop_phrase.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/time/date_text.dart';
import '../../core/widgets/bus_badge.dart';
import '../../domain/home/home_state.dart';
import '../../domain/time/tashkent.dart';
import '../../l10n/generated/app_localizations.dart';
import '../routes/route_row.dart';

/// The next trip, big (design 03): `signal` while there is time, `alert`
/// when late, `tile` on the way (SPEC §6).
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.hero,
    required this.now,
    required this.language,
    required this.onBusPassed,
    required this.onLeft,
    required this.onNextBus,
  });

  final HeroTrip hero;
  final DateTime now;
  final AppLanguage language;
  final VoidCallback onBusPassed;
  final VoidCallback onLeft;
  final VoidCallback onNextBus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final trip = hero.occurrence;
    final route = trip.route;
    final status = hero.status;
    final color = switch (status) {
      Late() => AppColors.alert,
      OnTheWay() => AppColors.tile,
      _ => AppColors.signal,
    };
    final (big, side) = _headline(status, l10n);
    const ink = AppColors.onLight;
    final faint = ink.withValues(alpha: 0.12);

    return Semantics(
      container: true,
      label:
          '${route.name}. ${big.replaceAll('\n', ' ')} '
          '${side.replaceAll('\n', ' ')}',
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(28),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: ink),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      route.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyStrong.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: faint,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      recurrenceLabel(
                        route.recurrence,
                        l10n,
                        language,
                        short: true,
                      ),
                      style: AppText.label.copyWith(fontSize: 12, color: ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ExcludeSemantics(
                    child: Text(
                      big,
                      style: AppText.countdown.copyWith(
                        color: ink,
                        height: 0.9,
                        fontSize: big.length > 3 ? 56 : 88,
                        letterSpacing: big.length > 3 ? -2 : -4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: ExcludeSemantics(
                        child: Text(
                          side,
                          style: AppText.bodyStrong.copyWith(
                            fontSize: 17,
                            height: 1.25,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _DashedRule(color: ink.withValues(alpha: 0.35)),
              const SizedBox(height: 14),
              Row(
                children: [
                  _Fact(l10n.heroLeave, clockTime(trip.leaveAt)),
                  _Fact(l10n.heroWalk, '${route.walkMin} ${l10n.minShort}'),
                  _Fact(l10n.heroBus, clockTime(trip.busAt)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  BusBadge(
                    route.busNumber,
                    style: BusBadgeStyle.onHero,
                    heroColor: color,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.stopLabel(stopForPhrase(l10n, route.stopName)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyStrong.copyWith(
                        fontSize: 14,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _HeroButton(
                      label: l10n.busPassed,
                      onPressed: onBusPassed,
                    ),
                  ),
                  if (status is! OnTheWay) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: status is Late
                          ? _HeroButton(
                              label: l10n.actionNextBus,
                              filled: true,
                              onPressed: onNextBus,
                            )
                          : _HeroButton(
                              label: l10n.actionLeft,
                              filled: true,
                              onPressed: onLeft,
                            ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The big text and the two lines beside it.
  (String, String) _headline(HeroStatus status, AppLocalizations l10n) {
    final leave = clockTime(hero.occurrence.leaveAt);
    return switch (status) {
      Upcoming(:final minutesToLeave) => (
        '$minutesToLeave',
        l10n.heroUpcoming(minutesToLeave),
      ),
      TodayLater() => (leave, l10n.heroTodayLater),
      LaterDay(daysAhead: 1) => (leave, l10n.heroTomorrow),
      LaterDay() => (
        leave,
        l10n.heroOnDay(
          weekdayOn(Tashkent.dateOf(hero.occurrence.leaveAt).weekday, language),
        ),
      ),
      LeaveNow(:final minutesToBus) => (
        l10n.heroLeaveNowBig,
        l10n.heroLeaveNow(minutesToBus),
      ),
      Late(:final minutesToBus) => (
        '$minutesToBus',
        l10n.heroLate(minutesToBus),
      ),
      OnTheWay(:final minutesToBus) => (
        '$minutesToBus',
        l10n.heroOnTheWay(minutesToBus),
      ),
    };
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppText.label.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.onLight,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppText.badge.copyWith(
              fontSize: 17,
              color: AppColors.onLight,
            ),
          ),
        ],
      ),
    );
  }
}

/// The 1.5 px dashed line between the countdown and the facts.
class _DashedRule extends StatelessWidget {
  const _DashedRule({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const dash = 6.0, gap = 4.0;
        final count = (constraints.maxWidth / (dash + gap)).floor();
        return Row(
          children: [
            for (var i = 0; i < count; i++) ...[
              Container(width: dash, height: 1.5, color: color),
              if (i < count - 1) const SizedBox(width: gap),
            ],
          ],
        );
      },
    );
  }
}

/// 48 high, radius 16: outlined in the ink colour, or filled with it.
class _HeroButton extends StatelessWidget {
  const _HeroButton({
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? AppColors.onLight : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: filled
            ? BorderSide.none
            : const BorderSide(color: AppColors.onLight, width: 1.5),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.bodyStrong.copyWith(
                fontSize: 15,
                color: filled ? AppColors.text : AppColors.onLight,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
