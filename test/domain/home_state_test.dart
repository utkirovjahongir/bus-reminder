import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/home/home_state.dart';
import 'package:vaqtida/domain/model/bus_route.dart';
import 'package:vaqtida/domain/model/occurrence.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/time/local_date.dart';

import 'fixtures.dart';

HomeState home(
  List<BusRoute> routes,
  DateTime now, [
  Iterable<OccurrenceOverride> overrides = const [],
]) => resolveHomeState(routes: routes, overrides: overrides, now: now);

HeroStatus status(
  List<BusRoute> routes,
  DateTime now, [
  Iterable<OccurrenceOverride> overrides = const [],
]) => (home(routes, now, overrides) as HeroTrip).status;

HeroTrip hero(
  List<BusRoute> routes,
  DateTime now, [
  Iterable<OccurrenceOverride> overrides = const [],
]) => home(routes, now, overrides) as HeroTrip;

Matcher upcoming(int minutes) =>
    isA<Upcoming>().having((s) => s.minutesToLeave, 'minutesToLeave', minutes);
Matcher leaveNow(int minutes) =>
    isA<LeaveNow>().having((s) => s.minutesToBus, 'minutesToBus', minutes);
Matcher late(int minutes) =>
    isA<Late>().having((s) => s.minutesToBus, 'minutesToBus', minutes);
Matcher laterDay(int days) =>
    isA<LaterDay>().having((s) => s.daysAhead, 'daysAhead', days);

void main() {
  final bus = route(); // 08:20 bus, leave 08:11, buffer 2

  group('empty states', () {
    test('no routes, or none active', () {
      expect(home([], tk(friday, 7, 0)), isA<NoActiveRoutes>());
      expect(
        home([route(paused: true)], tk(friday, 7, 0)),
        isA<NoActiveRoutes>(),
      );
    });

    test('active routes but no bus ahead', () {
      final gone = route(recurrence: Once(friday));
      expect(home([gone], tk(friday, 9, 0)), isA<NothingAhead>());
    });
  });

  group('upcoming countdown, rounded up', () {
    test('08:03 → 8 minutes to leave', () {
      expect(status([bus], tk(friday, 8, 3)), upcoming(8));
    });

    test('08:03:30 → still 8 (7.5 rounds up)', () {
      expect(status([bus], tk(friday, 8, 3, 30)), upcoming(8));
    });

    test('08:10:01 → 1', () {
      expect(status([bus], tk(friday, 8, 10, 1)), upcoming(1));
    });

    test('99 minutes is a number, 100 is a time', () {
      expect(status([bus], tk(friday, 6, 32)), upcoming(99));
      expect(status([bus], tk(friday, 6, 31)), isA<TodayLater>());
    });

    test('counts down across midnight too', () {
      final night = route(busTime: 30); // 00:30 bus, leave 00:21
      expect(status([night], tk(friday, 23, 30)), upcoming(51));
    });
  });

  group('later', () {
    test('tomorrow, more than 99 minutes away', () {
      expect(status([bus], tk(friday, 9, 0)), laterDay(1));
    });

    test('weekdays on Friday after the bus: Monday, three days ahead', () {
      final workdays = route(recurrence: const Weekdays());
      expect(status([workdays], tk(friday, 9, 0)), laterDay(3));
    });
  });

  group('leave now, then late', () {
    test('from leave time for the buffer', () {
      expect(status([bus], tk(friday, 8, 11)), leaveNow(9));
      expect(status([bus], tk(friday, 8, 12, 59)), leaveNow(8));
    });

    test('after the buffer, until the bus', () {
      expect(status([bus], tk(friday, 8, 13)), late(7));
      expect(status([bus], tk(friday, 8, 19, 59)), late(1));
    });

    test('a zero buffer still shows "Hozir chiqing" for a minute', () {
      final tight = route(bufferMin: 0); // leave 08:13
      expect(status([tight], tk(friday, 8, 13, 30)), leaveNow(7));
      expect(status([tight], tk(friday, 8, 14)), late(6));
    });

    test('once the bus has come, the hero is the next trip', () {
      final next = hero([bus], tk(friday, 8, 20));
      expect(next.occurrence.serviceDate, friday.addDays(1));
      expect(next.status, laterDay(1));
    });
  });

  test('Chiqdim: on the way until the bus', () {
    final left = OccurrenceOverride(
      routeId: 1,
      serviceDate: friday,
      leftAt: tk(friday, 8, 4),
    );
    expect(
      status([bus], tk(friday, 8, 5), [left]),
      isA<OnTheWay>().having((s) => s.minutesToBus, 'minutesToBus', 15),
    );
  });

  test('a skipped trip is never the hero', () {
    final skip = OccurrenceOverride(
      routeId: 1,
      serviceDate: friday,
      skipped: true,
    );
    expect(
      hero([bus], tk(friday, 7, 0), [skip]).occurrence.serviceDate,
      friday.addDays(1),
    );
  });

  test('the hero is the earliest leave time, not the earliest bus', () {
    final farStop = route(
      id: 2,
      busTime: 8 * 60 + 30,
      walkMin: 25,
    ); // leave 08:03
    final trip = hero([bus, farStop], tk(friday, 7, 0)).occurrence;
    expect(trip.route.id, 2);
    expect(hm(trip.leaveAt), '08:03');
  });

  test('equal leave times: the earlier bus, then the lower id', () {
    // Both leave at 08:11: route 3 has the 08:15 bus, route 2 the 08:20 one.
    final nearStop = route(id: 3, busTime: 8 * 60 + 15, walkMin: 2);
    expect(hero([bus, nearStop], tk(friday, 7, 0)).occurrence.route.id, 3);
    final twin = route(id: 2);
    expect(hero([twin, bus], tk(friday, 7, 0)).occurrence.route.id, 1);
  });

  test('a bus moved past midnight still belongs to its day', () {
    final lateBus = route(busTime: 23 * 60 + 50); // leave 23:41
    final moved = OccurrenceOverride(
      routeId: 1,
      serviceDate: friday,
      busShiftMin: 15,
    );
    final saturday = LocalDate(2026, 10, 10);
    final next = hero([lateBus], tk(saturday, 0, 1), [moved]);
    expect(next.occurrence.serviceDate, friday);
    expect(hm(next.occurrence.busAt), '00:05');
    expect(next.status, late(4)); // leave 23:56, buffer over at 23:58
  });

  test('greeting by Tashkent time of day', () {
    Greeting at(int h, int m) => greetingAt(tk(friday, h, m));
    expect(at(4, 59), Greeting.night);
    expect(at(5, 0), Greeting.morning);
    expect(at(10, 59), Greeting.morning);
    expect(at(11, 0), Greeting.day);
    expect(at(16, 59), Greeting.day);
    expect(at(17, 0), Greeting.evening);
    expect(at(22, 59), Greeting.evening);
    expect(at(23, 0), Greeting.night);
  });
}
