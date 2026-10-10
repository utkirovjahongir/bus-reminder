import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/time/local_date.dart';
import 'package:vaqtida/domain/time/tashkent.dart';

void main() {
  group('LocalDate', () {
    test('knows its ISO weekday', () {
      expect(LocalDate(2026, 10, 9).weekday, DateTime.friday);
      expect(LocalDate(2026, 10, 12).weekday, DateTime.monday);
      expect(LocalDate(2026, 10, 11).weekday, DateTime.sunday);
    });

    test('adds days across months, years and leap days', () {
      expect(LocalDate(2026, 10, 31).addDays(1), LocalDate(2026, 11, 1));
      expect(LocalDate(2026, 12, 31).addDays(1), LocalDate(2027, 1, 1));
      expect(LocalDate(2028, 2, 28).addDays(1), LocalDate(2028, 2, 29));
      expect(LocalDate(2026, 3, 1).addDays(-1), LocalDate(2026, 2, 28));
    });

    test('round-trips through the epoch day and ISO text', () {
      final date = LocalDate(2026, 10, 9);
      expect(LocalDate.fromEpochDay(date.epochDay), date);
      expect(LocalDate(1970, 1, 1).epochDay, 0);
      expect(date.toIso(), '2026-10-09');
      expect(LocalDate.parse('2026-10-09'), date);
      expect(LocalDate(2026, 1, 5).toIso(), '2026-01-05');
    });

    test('rejects text that is not a real YYYY-MM-DD date', () {
      for (final bad in ['2026-02-30', '2026-1-5', '09.10.2026', '']) {
        expect(() => LocalDate.parse(bad), throwsFormatException, reason: bad);
      }
    });

    test('compares and counts days', () {
      final a = LocalDate(2026, 10, 9);
      final b = LocalDate(2026, 10, 12);
      expect(a.isBefore(b), isTrue);
      expect(b.isAfter(a), isTrue);
      expect(a.daysUntil(b), 3);
      expect(b.daysUntil(a), -3);
      expect(a.compareTo(b), lessThan(0));
      expect({a, LocalDate(2026, 10, 9)}, hasLength(1));
    });
  });

  group('Tashkent (UTC+05:00)', () {
    test('turns a date and a time into the right UTC instant', () {
      final date = LocalDate(2026, 10, 9);
      expect(Tashkent.at(date, 8 * 60 + 20), DateTime.utc(2026, 10, 9, 3, 20));
      expect(Tashkent.at(date, -14), DateTime.utc(2026, 10, 8, 18, 46));
      expect(Tashkent.at(date, 24 * 60 + 5), DateTime.utc(2026, 10, 9, 19, 5));
    });

    test('reads the Tashkent date and time, not the UTC ones', () {
      final lateUtc = DateTime.utc(2026, 10, 9, 19, 30); // 00:30 in Tashkent
      expect(Tashkent.dateOf(lateUtc), LocalDate(2026, 10, 10));
      expect(Tashkent.minuteOfDay(lateUtc), 30);
    });

    test('gives the same answer for the same instant in any DateTime zone', () {
      final utc = DateTime.utc(2026, 10, 9, 18, 59);
      expect(Tashkent.dateOf(utc.toLocal()), Tashkent.dateOf(utc));
      expect(Tashkent.minuteOfDay(utc.toLocal()), 23 * 60 + 59);
    });
  });
}
