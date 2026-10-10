import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/time/local_date.dart';

import 'fixtures.dart';

void main() {
  final week = [for (var i = 0; i < 7; i++) friday.addDays(i)]; // Fri … Thu

  List<int> runsOn(Recurrence r) => [
    for (final d in week)
      if (r.matches(d)) d.weekday,
  ]..sort();

  test('daily runs every day, weekdays Monday to Friday', () {
    expect(runsOn(const Daily()), [1, 2, 3, 4, 5, 6, 7]);
    expect(runsOn(const Weekdays()), [1, 2, 3, 4, 5]);
  });

  test('custom runs on its days only', () {
    expect(runsOn(Custom({1, 3, 5})), [1, 3, 5]);
    expect(runsOn(Custom({})), isEmpty);
  });

  test('once runs on its date only', () {
    final once = Once(LocalDate(2026, 10, 14));
    expect(
      [
        for (final d in week)
          if (once.matches(d)) d,
      ],
      [LocalDate(2026, 10, 14)],
    );
  });

  group('tapping a day chip switches to custom', () {
    test('from weekdays, adding Saturday', () {
      expect(const Weekdays().toggleDay(6), Custom({1, 2, 3, 4, 5, 6}));
    });

    test('from weekdays, removing Monday', () {
      expect(const Weekdays().toggleDay(1), Custom({2, 3, 4, 5}));
    });

    test('from daily, removing Sunday', () {
      expect(const Daily().toggleDay(7), Custom({1, 2, 3, 4, 5, 6}));
    });

    test('within custom, on and off again', () {
      final on = Custom({1}).toggleDay(3);
      expect(on, Custom({1, 3}));
      expect(on.toggleDay(3), Custom({1}));
      expect(Custom({1}).toggleDay(1), Custom({}));
    });

    test('custom stays custom even when it equals weekdays', () {
      expect(Custom({1, 2, 3, 4}).toggleDay(5), isA<Custom>());
    });
  });

  test('custom compares by its set of days', () {
    expect(Custom({5, 1, 3}), Custom({1, 3, 5}));
    expect(Custom({1, 3}), isNot(Custom({1, 3, 5})));
    expect(Custom({5, 1, 3}).hashCode, Custom({1, 3, 5}).hashCode);
  });

  test('custom rejects a weekday outside 1–7', () {
    expect(() => Custom({0}), throwsRangeError);
    expect(() => Custom({8}), throwsRangeError);
  });
}
