import '../time/local_date.dart';
import 'bus_route.dart';

/// Changes to one trip, key `(routeId, serviceDate)` (docs/SPEC.md §2).
final class OccurrenceOverride {
  const OccurrenceOverride({
    required this.routeId,
    required this.serviceDate,
    this.leftAt,
    this.busShiftMin = 0,
    this.skipped = false,
  });

  final int routeId;
  final LocalDate serviceDate;

  /// When the user tapped "Chiqdim" (UTC).
  final DateTime? leftAt;

  /// Minutes added by "Keyingi avtobus", cumulative.
  final int busShiftMin;

  /// "Bugun kerak emas" (later feature).
  final bool skipped;

  @override
  bool operator ==(Object other) =>
      other is OccurrenceOverride &&
      other.routeId == routeId &&
      other.serviceDate == serviceDate &&
      other.leftAt == leftAt &&
      other.busShiftMin == busShiftMin &&
      other.skipped == skipped;

  @override
  int get hashCode =>
      Object.hash(routeId, serviceDate, leftAt, busShiftMin, skipped);
}

/// One trip of a route: the bus on [serviceDate] and the times worked back
/// from it (docs/SPEC.md §3).
final class Occurrence {
  const Occurrence({
    required this.route,
    required this.serviceDate,
    required this.busAt,
    this.override,
  });

  final BusRoute route;

  /// The Tashkent date of the bus.
  final LocalDate serviceDate;

  /// When the bus comes (UTC), with any "Keyingi avtobus" shift applied.
  final DateTime busAt;
  final OccurrenceOverride? override;

  /// busAt − walk − buffer.
  DateTime get leaveAt =>
      busAt.subtract(Duration(minutes: route.walkMin + route.bufferMin));

  /// leaveAt − lead.
  DateTime get remindAt => leaveAt.subtract(Duration(minutes: route.leadMin));

  bool get left => override?.leftAt != null;
  bool get skipped => override?.skipped ?? false;
}
