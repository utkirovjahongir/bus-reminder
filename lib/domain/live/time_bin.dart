import '../time/tashkent.dart';

/// Weekday or weekend in Tashkent. Kept open: if data shows Saturday runs
/// like neither, it gets its own value (docs/SPEC.md §10).
enum DayType { weekday, weekend }

/// Parts of a Tashkent day with different traffic.
enum DayPeriod {
  /// 05–07.
  early,

  /// 07–10.
  morningPeak,

  /// 10–16.
  midday,

  /// 16–20.
  eveningPeak,

  /// 20–05.
  late,
}

/// One cell of the travel model: speeds and factors are learned per bin.
typedef TimeBin = ({DayType day, DayPeriod period});

/// The bin a bus is in at [instant] (any zone; read in Tashkent time).
TimeBin binAt(DateTime instant) {
  final minute = Tashkent.minuteOfDay(instant);
  final weekday = Tashkent.dateOf(instant).weekday;
  final period = switch (minute ~/ 60) {
    5 || 6 => DayPeriod.early,
    7 || 8 || 9 => DayPeriod.morningPeak,
    >= 10 && < 16 => DayPeriod.midday,
    >= 16 && < 20 => DayPeriod.eveningPeak,
    _ => DayPeriod.late,
  };
  return (
    day: weekday >= DateTime.saturday ? DayType.weekend : DayType.weekday,
    period: period,
  );
}

DayType dayTypeAt(DateTime instant) => binAt(instant).day;
