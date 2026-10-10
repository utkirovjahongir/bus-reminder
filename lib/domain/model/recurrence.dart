import '../time/local_date.dart';

/// When a route runs (docs/SPEC.md §2). Weekdays are ISO: Monday = 1 …
/// Sunday = 7. Always checked against the date of the bus.
sealed class Recurrence {
  const Recurrence();

  bool matches(LocalDate serviceDate);

  /// The weekdays the day chips show as selected; empty for [Once].
  Set<int> get days;

  /// Tapping a day chip: the result is always [Custom], starting from the
  /// days selected now with [weekday] toggled.
  Custom toggleDay(int weekday) {
    final next = {...days};
    if (!next.remove(weekday)) next.add(weekday);
    return Custom(next);
  }
}

/// One trip on [date]; the route is archived after it.
final class Once extends Recurrence {
  const Once(this.date);

  final LocalDate date;

  @override
  bool matches(LocalDate serviceDate) => serviceDate == date;

  @override
  Set<int> get days => const {};

  @override
  bool operator ==(Object other) => other is Once && other.date == date;

  @override
  int get hashCode => Object.hash(Once, date);
}

final class Daily extends Recurrence {
  const Daily();

  @override
  bool matches(LocalDate serviceDate) => true;

  @override
  Set<int> get days => const {1, 2, 3, 4, 5, 6, 7};

  @override
  bool operator ==(Object other) => other is Daily;

  @override
  int get hashCode => (Daily).hashCode;
}

/// Monday to Friday.
final class Weekdays extends Recurrence {
  const Weekdays();

  @override
  bool matches(LocalDate serviceDate) => serviceDate.weekday <= 5;

  @override
  Set<int> get days => const {1, 2, 3, 4, 5};

  @override
  bool operator ==(Object other) => other is Weekdays;

  @override
  int get hashCode => (Weekdays).hashCode;
}

/// Any set of weekdays. An empty set is allowed while editing but cannot be
/// saved (`RouteProblem.noDaysChosen`).
final class Custom extends Recurrence {
  Custom(Iterable<int> days) : days = Set.unmodifiable(days) {
    for (final day in this.days) {
      RangeError.checkValueInInterval(day, 1, 7, 'weekday');
    }
  }

  @override
  final Set<int> days;

  @override
  bool matches(LocalDate serviceDate) => days.contains(serviceDate.weekday);

  @override
  bool operator ==(Object other) =>
      other is Custom &&
      other.days.length == days.length &&
      other.days.containsAll(days);

  @override
  int get hashCode => Object.hash(Custom, Object.hashAllUnordered(days));
}
