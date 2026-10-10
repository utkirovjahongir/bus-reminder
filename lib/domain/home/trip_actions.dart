import '../model/occurrence.dart';

/// "Chiqdim": the user left for this trip (docs/SPEC.md §6). Its reminders
/// are dropped at the next reconcile.
OccurrenceOverride markLeft(Occurrence trip, DateTime now) {
  final base = _overrideOf(trip);
  return OccurrenceOverride(
    routeId: base.routeId,
    serviceDate: base.serviceDate,
    leftAt: now.toUtc(),
    busShiftMin: base.busShiftMin,
    skipped: base.skipped,
  );
}

/// "Keyingi avtobus": this trip moves to the next bus, by the route's
/// interval or 15 minutes (docs/SPEC.md §3). A Chiqdim on it is cleared:
/// the user missed the bus.
OccurrenceOverride nextBusOverride(Occurrence trip) {
  final base = _overrideOf(trip);
  return OccurrenceOverride(
    routeId: base.routeId,
    serviceDate: base.serviceDate,
    busShiftMin: base.busShiftMin + trip.route.nextBusStepMin,
    skipped: base.skipped,
  );
}

OccurrenceOverride _overrideOf(Occurrence trip) =>
    trip.override ??
    OccurrenceOverride(routeId: trip.route.id, serviceDate: trip.serviceDate);
