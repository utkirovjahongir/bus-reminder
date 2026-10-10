/// A calendar date with no time of day and no zone: one Tashkent day
/// (docs/SPEC.md §1). Out-of-range parts roll over like [DateTime]'s
/// (`LocalDate(2026, 10, 32)` is 1 November).
final class LocalDate implements Comparable<LocalDate> {
  LocalDate(int year, int month, int day)
    : _utc = DateTime.utc(year, month, day);

  LocalDate.fromEpochDay(int epochDay)
    : _utc = DateTime.utc(1970, 1, 1 + epochDay);

  /// Parses `YYYY-MM-DD`; throws [FormatException] on anything else.
  factory LocalDate.parse(String iso) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
    if (match == null) throw FormatException('Not a YYYY-MM-DD date', iso);
    int part(int group) => int.parse(match[group]!);
    final (year, month, day) = (part(1), part(2), part(3));
    final date = LocalDate(year, month, day);
    if (date.month != month || date.day != day) {
      throw FormatException('No such date', iso);
    }
    return date;
  }

  /// Midnight UTC of this date; only a carrier for the calendar fields.
  final DateTime _utc;

  int get year => _utc.year;
  int get month => _utc.month;
  int get day => _utc.day;

  /// ISO weekday: Monday = 1 … Sunday = 7.
  int get weekday => _utc.weekday;

  /// Days since 1970-01-01.
  int get epochDay =>
      _utc.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  LocalDate addDays(int days) => LocalDate(year, month, day + days);

  /// Whole days from this date to [other] (negative when [other] is earlier).
  int daysUntil(LocalDate other) => other.epochDay - epochDay;

  bool isBefore(LocalDate other) => epochDay < other.epochDay;
  bool isAfter(LocalDate other) => epochDay > other.epochDay;

  String toIso() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  @override
  int compareTo(LocalDate other) => epochDay.compareTo(other.epochDay);

  @override
  bool operator ==(Object other) =>
      other is LocalDate && other.epochDay == epochDay;

  @override
  int get hashCode => epochDay.hashCode;

  @override
  String toString() => toIso();
}
