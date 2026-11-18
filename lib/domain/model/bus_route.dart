import 'recurrence.dart';

/// A saved route: which bus, at which stop, at what time, how often
/// (docs/SPEC.md §2). Named `BusRoute` because Flutter already has a `Route`.
final class BusRoute {
  const BusRoute({
    required this.id,
    required this.name,
    this.stopId,
    required this.stopName,
    this.stopTowards,
    required this.busNumber,
    this.patternId,
    required this.busTime,
    required this.walkMin,
    required this.bufferMin,
    required this.leadMin,
    this.intervalMin,
    required this.recurrence,
    this.paused = false,
    this.archivedAt,
  });

  final int id;
  final String name;

  /// Null when the stop was typed by hand ("Roʻyxatda yoʻq").
  final String? stopId;

  /// A copy, so a stops-data update never breaks a saved route.
  final String stopName;
  final String? stopTowards;
  final String busNumber;

  /// The bus in one direction at this stop (docs/SPEC.md §7, Route
  /// patterns); null for free text or when the stops data has none.
  final String? patternId;

  /// Minutes after Tashkent midnight, 0–1439.
  final int busTime;
  final int walkMin;
  final int bufferMin;
  final int leadMin;

  /// "Avtobus har N daqiqada"; null when the user did not say.
  final int? intervalMin;
  final Recurrence recurrence;
  final bool paused;

  /// Only `Once` routes get archived, after their trip.
  final DateTime? archivedAt;

  /// Schedules reminders and can be the Home hero.
  bool get isActive => !paused && archivedAt == null;

  /// What "Keyingi avtobus" adds: the user's interval, or 15 minutes.
  int get nextBusStepMin => intervalMin ?? RouteLimits.defaultIntervalMin;
}

/// The ranges the wizard's steppers and [BusRoute] validation use
/// (docs/SPEC.md §2, design 06).
abstract final class RouteLimits {
  static const nameMaxLength = 30;
  static const walkMin = 1;
  static const walkMax = 60;
  static const bufferMin = 0;
  static const bufferMax = 15;
  static const leadMin = 5;
  static const leadMax = 30;
  static const leadStep = 5;
  static const intervalMin = 5;
  static const intervalMax = 60;
  static const defaultIntervalMin = 15;
  static const lastMinuteOfDay = 24 * 60 - 1;
}
