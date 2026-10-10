import '../arrival/arrival_source.dart';
import '../model/bus_route.dart';
import '../model/occurrence.dart';
import '../time/local_date.dart';
import '../time/tashkent.dart';

/// Overrides looked up by `(routeId, serviceDate)`.
final class OverrideIndex {
  OverrideIndex(Iterable<OccurrenceOverride> overrides)
    : _byKey = {
        for (final o in overrides) (o.routeId, o.serviceDate.epochDay): o,
      };

  final Map<(int, int), OccurrenceOverride> _byKey;

  OccurrenceOverride? of(int routeId, LocalDate serviceDate) =>
      _byKey[(routeId, serviceDate.epochDay)];
}

/// The trip of [route] on [serviceDate], or null when the route does not run
/// that day or [busTimes] has no bus. Paused, archived and skipped are the
/// caller's business.
Occurrence? occurrenceOn(
  BusRoute route,
  LocalDate serviceDate, {
  required BusTimes busTimes,
  OccurrenceOverride? override,
}) {
  if (!route.recurrence.matches(serviceDate)) return null;
  final minutes = busTimes.busTime(route, serviceDate);
  if (minutes == null) return null;
  return Occurrence(
    route: route,
    serviceDate: serviceDate,
    busAt: Tashkent.at(serviceDate, minutes + (override?.busShiftMin ?? 0)),
    override: override,
  );
}
