import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/arrival/arrival_source.dart';
import 'package:vaqtida/domain/model/occurrence.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/time/local_date.dart';

import 'fixtures.dart';

/// Value equality that repositories and reconcile will rely on.
void main() {
  test('recurrences compare by value', () {
    expect(Once(friday), Once(LocalDate(2026, 10, 9)));
    expect(Once(friday).hashCode, Once(LocalDate(2026, 10, 9)).hashCode);
    expect(Once(friday), isNot(Once(friday.addDays(1))));
    // ignore: prefer_const_constructors
    expect(Daily(), const Daily());
    // ignore: prefer_const_constructors
    expect(Weekdays().hashCode, const Weekdays().hashCode);
    expect(const Daily(), isNot(const Weekdays()));
    expect(Custom({1, 2, 3, 4, 5}), isNot(const Weekdays()));
  });

  test('overrides compare by every field', () {
    OccurrenceOverride make({int shift = 0, DateTime? leftAt}) =>
        OccurrenceOverride(
          routeId: 1,
          serviceDate: friday,
          busShiftMin: shift,
          leftAt: leftAt,
        );
    expect(make(), make());
    expect(make().hashCode, make().hashCode);
    expect(make(shift: 15), isNot(make()));
    expect(make(leftAt: tk(friday, 8, 0)), isNot(make()));
  });

  test('the MVP arrival source answers with the saved bus time', () async {
    final r = route(busTime: 18 * 60 + 4);
    final times = await const UserEnteredArrivalSource().resolve(
      [r],
      friday,
      28,
    );
    expect(times.busTime(r, friday), 18 * 60 + 4);
    expect(times.busTime(r, friday.addDays(20)), 18 * 60 + 4);
  });
}
