import '../time/tashkent.dart';
import 'bus_route.dart';
import 'recurrence.dart';

/// Why a route cannot be saved; the wizard shows one message per problem.
enum RouteProblem {
  nameMissing,
  nameTooLong,
  stopMissing,
  busNumberMissing,
  busTimeOutOfRange,
  walkOutOfRange,
  bufferOutOfRange,
  leadOutOfRange,
  intervalOutOfRange,

  /// "Kamida bitta kunni tanlang".
  noDaysChosen,

  /// "Bu vaqt oʻtib ketgan": a one-time trip whose bus has gone.
  onceInPast,
}

/// The problems that stop [route] from being saved at [now]; empty when it
/// can be saved (docs/SPEC.md §2).
Set<RouteProblem> validateRoute(BusRoute route, {required DateTime now}) {
  bool outside(int value, int min, int max) => value < min || value > max;
  final name = route.name.trim();

  return {
    if (name.isEmpty) RouteProblem.nameMissing,
    if (name.runes.length > RouteLimits.nameMaxLength) RouteProblem.nameTooLong,
    if (route.stopName.trim().isEmpty) RouteProblem.stopMissing,
    if (route.busNumber.trim().isEmpty) RouteProblem.busNumberMissing,
    if (outside(route.busTime, 0, RouteLimits.lastMinuteOfDay))
      RouteProblem.busTimeOutOfRange,
    if (outside(route.walkMin, RouteLimits.walkMin, RouteLimits.walkMax))
      RouteProblem.walkOutOfRange,
    if (outside(route.bufferMin, RouteLimits.bufferMin, RouteLimits.bufferMax))
      RouteProblem.bufferOutOfRange,
    if (outside(route.leadMin, RouteLimits.leadMin, RouteLimits.leadMax) ||
        route.leadMin % RouteLimits.leadStep != 0)
      RouteProblem.leadOutOfRange,
    if (route.intervalMin case final interval?
        when outside(
          interval,
          RouteLimits.intervalMin,
          RouteLimits.intervalMax,
        ))
      RouteProblem.intervalOutOfRange,
    if (route.recurrence case Custom(:final days) when days.isEmpty)
      RouteProblem.noDaysChosen,
    if (route.recurrence case Once(:final date)
        when !Tashkent.at(date, route.busTime).isAfter(now))
      RouteProblem.onceInPast,
  };
}
