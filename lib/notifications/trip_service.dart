import 'package:clock/clock.dart';

import '../data/repositories/override_repository.dart';
import '../data/repositories/route_repository.dart';
import '../data/repositories/tap_repository.dart';
import '../domain/arrival/arrival_source.dart';
import '../domain/home/trip_actions.dart';
import '../domain/model/occurrence.dart';
import '../domain/model/tap.dart';
import '../domain/planner/occurrences.dart';
import '../domain/time/local_date.dart';
import 'reminder_scheduler.dart';

/// What the user does with one trip, from a notification or from Home:
/// Chiqdim, Keyingi avtobus, Avtobus oʻtdi (docs/SPEC.md §3, §6).
final class TripService {
  TripService({
    required this._routes,
    required this._overrides,
    required this._taps,
    required this._scheduler,
    this._arrivals = const UserEnteredArrivalSource(),
    Clock? clock,
  }) : _clock = clock ?? const Clock();

  final RouteRepository _routes;
  final OverrideRepository _overrides;
  final TapRepository _taps;
  final ReminderScheduler _scheduler;
  final ArrivalSource _arrivals;
  final Clock _clock;

  /// The trip as it stands now, or null when the route is gone or does not
  /// run that day.
  Future<Occurrence?> trip(int routeId, LocalDate serviceDate) async {
    final route = await _routes.byId(routeId);
    if (route == null) return null;
    final busTimes = await _arrivals.resolve([route], serviceDate, 1);
    return occurrenceOn(
      route,
      serviceDate,
      busTimes: busTimes,
      override: await _overrides.find(routeId, serviceDate),
    );
  }

  /// Chiqdim: the trip's reminders go, the press is kept.
  Future<void> left(Occurrence trip, {required TapSource source}) async {
    final now = _clock.now();
    await _overrides.save(markLeft(trip, now));
    await _taps.add(_tap(trip, TapKind.left, now, source));
    await _scheduler.reconcile('chiqdim');
  }

  /// Keyingi avtobus: this trip moves by the route's interval. Returns the
  /// moved trip.
  Future<Occurrence> nextBus(Occurrence trip) async {
    final moved = nextBusOverride(trip);
    await _overrides.save(moved);
    await _scheduler.reconcile('keyingi avtobus');
    return Occurrence(
      route: trip.route,
      serviceDate: trip.serviceDate,
      busAt: trip.busAt.add(Duration(minutes: trip.route.nextBusStepMin)),
      override: moved,
    );
  }

  /// Avtobus oʻtdi: only recorded, with the time the user expected.
  Future<void> busPassed(Occurrence trip, {required TapSource source}) =>
      _taps.add(_tap(trip, TapKind.busPassed, _clock.now(), source));

  static Tap _tap(Occurrence trip, TapKind kind, DateTime at, TapSource s) =>
      Tap(
        kind: kind,
        at: at.toUtc(),
        routeId: trip.route.id,
        serviceDate: trip.serviceDate,
        stopId: trip.route.stopId,
        stopName: trip.route.stopName,
        busNumber: trip.route.busNumber,
        scheduledBusAt: trip.busAt,
        source: s,
      );
}
