import 'dart:math' as math;

import '../arrival/arrival_source.dart';
import '../model/bus_route.dart';
import '../model/occurrence.dart';
import '../planner/occurrences.dart';
import '../planner/reminder_planner.dart';
import '../time/tashkent.dart';

/// What the Home screen shows (docs/SPEC.md §6).
sealed class HomeState {
  const HomeState();
}

/// No route is active: the empty state with "Yoʻnalish qoʻshish".
final class NoActiveRoutes extends HomeState {
  const NoActiveRoutes();
}

/// Routes are active but none has a bus in the planning window.
final class NothingAhead extends HomeState {
  const NothingAhead();
}

/// The next trip, big.
final class HeroTrip extends HomeState {
  const HeroTrip(this.occurrence, this.status);

  final Occurrence occurrence;
  final HeroStatus status;
}

sealed class HeroStatus {
  const HeroStatus();
}

/// "N daqiqadan keyin uydan chiqing", N ≤ 99.
final class Upcoming extends HeroStatus {
  const Upcoming(this.minutesToLeave);

  final int minutesToLeave;
}

/// "Bugun 18:04 da chiqasiz".
final class TodayLater extends HeroStatus {
  const TodayLater();
}

/// "Ertaga 08:11 da chiqasiz" when [daysAhead] is 1, else the weekday.
final class LaterDay extends HeroStatus {
  const LaterDay(this.daysAhead);

  final int daysAhead;
}

/// "Hozir chiqing": the bus comes in [minutesToBus].
final class LeaveNow extends HeroStatus {
  const LeaveNow(this.minutesToBus);

  final int minutesToBus;
}

/// "Shoshiling": past leave time plus buffer, the bus not gone yet.
final class Late extends HeroStatus {
  const Late(this.minutesToBus);

  final int minutesToBus;
}

/// "Yoʻldasiz": Chiqdim was tapped.
final class OnTheWay extends HeroStatus {
  const OnTheWay(this.minutesToBus);

  final int minutesToBus;
}

/// The longest countdown Home shows as a number.
const maxCountdownMinutes = 99;

HomeState resolveHomeState({
  required List<BusRoute> routes,
  Iterable<OccurrenceOverride> overrides = const [],
  required DateTime now,
  BusTimes busTimes = const RouteBusTimes(),
}) {
  final active = routes.where((r) => r.isActive).toList();
  if (active.isEmpty) return const NoActiveRoutes();

  final index = OverrideIndex(overrides);
  final today = Tashkent.dateOf(now);
  Occurrence? hero;
  for (final route in active) {
    // From yesterday: a bus moved past midnight still belongs to its day.
    for (var day = -1; day < ReminderPlanner.horizonDays; day++) {
      final date = today.addDays(day);
      final trip = occurrenceOn(
        route,
        date,
        busTimes: busTimes,
        override: index.of(route.id, date),
      );
      if (trip == null || trip.skipped || !trip.busAt.isAfter(now)) continue;
      if (hero == null || _comesFirst(trip, hero)) hero = trip;
    }
  }
  if (hero == null) return const NothingAhead();
  return HeroTrip(hero, _status(hero, now));
}

HeroStatus _status(Occurrence trip, DateTime now) {
  final toBus = _ceilMinutes(trip.busAt.difference(now));
  if (trip.left) return OnTheWay(toBus);

  if (now.isBefore(trip.leaveAt)) {
    final toLeave = _ceilMinutes(trip.leaveAt.difference(now));
    if (toLeave <= maxCountdownMinutes) return Upcoming(toLeave);
    final days = Tashkent.dateOf(now).daysUntil(Tashkent.dateOf(trip.leaveAt));
    return days == 0 ? const TodayLater() : LaterDay(days);
  }

  final leaveWindow = Duration(minutes: math.max(trip.route.bufferMin, 1));
  if (now.isBefore(trip.leaveAt.add(leaveWindow))) return LeaveNow(toBus);
  return Late(toBus);
}

bool _comesFirst(Occurrence a, Occurrence b) {
  final byLeave = a.leaveAt.compareTo(b.leaveAt);
  if (byLeave != 0) return byLeave < 0;
  final byBus = a.busAt.compareTo(b.busAt);
  if (byBus != 0) return byBus < 0;
  return a.route.id < b.route.id;
}

/// Minutes, rounded up: 7 min 30 s is "8 daqiqadan keyin".
int _ceilMinutes(Duration d) => (d.inSeconds / 60).ceil();

/// The Home greeting by Tashkent time of day.
enum Greeting {
  /// 05–11: Xayrli tong.
  morning,

  /// 11–17: Xayrli kun.
  day,

  /// 17–23: Xayrli kech.
  evening,

  /// 23–05: Xayrli tun.
  night,
}

Greeting greetingAt(DateTime now) => switch (Tashkent.minuteOfDay(now) ~/ 60) {
  >= 5 && < 11 => Greeting.morning,
  >= 11 && < 17 => Greeting.day,
  >= 17 && < 23 => Greeting.evening,
  _ => Greeting.night,
};
