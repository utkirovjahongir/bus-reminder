import 'local_date.dart';

/// Asia/Tashkent: UTC+05:00 all year, no daylight saving since 1992
/// (docs/SPEC.md §1). Every product time goes through here, whatever zone
/// the phone is set to.
abstract final class Tashkent {
  static const offset = Duration(hours: 5);

  /// The Tashkent calendar date at [instant].
  static LocalDate dateOf(DateTime instant) {
    final wall = _wall(instant);
    return LocalDate(wall.year, wall.month, wall.day);
  }

  /// Minutes after Tashkent midnight at [instant], 0–1439.
  static int minuteOfDay(DateTime instant) {
    final wall = _wall(instant);
    return wall.hour * 60 + wall.minute;
  }

  /// The UTC instant [minutes] after Tashkent midnight of [date]. [minutes]
  /// may be negative or past 1439 (a reminder the evening before, a bus
  /// moved past midnight).
  static DateTime at(LocalDate date, int minutes) => DateTime.utc(
    date.year,
    date.month,
    date.day,
    0,
    minutes,
  ).subtract(offset);

  static DateTime _wall(DateTime instant) => instant.toUtc().add(offset);
}
