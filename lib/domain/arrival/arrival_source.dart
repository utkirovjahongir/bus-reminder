import '../model/bus_route.dart';
import '../time/local_date.dart';

/// Where bus times come from (docs/SPEC.md §3). The MVP only has the time
/// the user entered; a live feed (ATTO, Ministry) will implement the same
/// interface without touching the planner.
abstract interface class ArrivalSource {
  /// Resolves the bus times for [days] days from [from], before planning, so
  /// the planner itself stays synchronous.
  Future<BusTimes> resolve(List<BusRoute> routes, LocalDate from, int days);
}

/// Bus times for a planning window, looked up synchronously.
abstract interface class BusTimes {
  /// Minutes after Tashkent midnight of [serviceDate], or null when there is
  /// no bus that day.
  int? busTime(BusRoute route, LocalDate serviceDate);
}

/// The MVP source: every trip uses the time saved on the route.
final class UserEnteredArrivalSource implements ArrivalSource {
  const UserEnteredArrivalSource();

  @override
  Future<BusTimes> resolve(
    List<BusRoute> routes,
    LocalDate from,
    int days,
  ) async => const RouteBusTimes();
}

/// [BusTimes] that answer with [BusRoute.busTime].
final class RouteBusTimes implements BusTimes {
  const RouteBusTimes();

  @override
  int? busTime(BusRoute route, LocalDate serviceDate) => route.busTime;
}
