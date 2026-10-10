import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/arrival/arrival_source.dart';
import 'package:vaqtida/domain/home/trip_actions.dart';
import 'package:vaqtida/domain/model/bus_route.dart';
import 'package:vaqtida/domain/model/occurrence.dart';
import 'package:vaqtida/domain/planner/occurrences.dart';

import 'fixtures.dart';

Occurrence tripOf(BusRoute r, [OccurrenceOverride? o]) =>
    occurrenceOn(r, friday, busTimes: const RouteBusTimes(), override: o)!;

void main() {
  test('Keyingi avtobus without an interval: the 08:35 bus (SPEC example)', () {
    final r = route();
    final moved = tripOf(r, nextBusOverride(tripOf(r)));
    expect(hm(moved.busAt), '08:35');
    expect(hm(moved.remindAt), '08:16');
    expect(hm(moved.leaveAt), '08:26');
  });

  test('Keyingi avtobus uses the route interval and adds up', () {
    final r = route(intervalMin: 10);
    final once = nextBusOverride(tripOf(r));
    final twice = nextBusOverride(tripOf(r, once));
    expect(once.busShiftMin, 10);
    expect(twice.busShiftMin, 20);
    expect(hm(tripOf(r, twice).busAt), '08:40');
  });

  test('Keyingi avtobus clears a Chiqdim: the bus was missed', () {
    final r = route();
    final left = markLeft(tripOf(r), tk(friday, 8, 5));
    expect(tripOf(r, left).left, isTrue);
    expect(tripOf(r, nextBusOverride(tripOf(r, left))).left, isFalse);
  });

  test('Chiqdim keeps a moved bus and stores UTC', () {
    final r = route();
    final moved = nextBusOverride(tripOf(r));
    final left = markLeft(tripOf(r, moved), tk(friday, 8, 20).toLocal());
    expect(left.busShiftMin, 15);
    expect(left.leftAt, tk(friday, 8, 20));
    expect(left.leftAt!.isUtc, isTrue);
  });
}
