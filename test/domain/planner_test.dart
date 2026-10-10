import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/arrival/arrival_source.dart';
import 'package:vaqtida/domain/model/bus_route.dart';
import 'package:vaqtida/domain/model/occurrence.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/planner/notification_ids.dart';
import 'package:vaqtida/domain/planner/reminder_planner.dart';
import 'package:vaqtida/domain/time/local_date.dart';

import 'fixtures.dart';

const planner = ReminderPlanner();
const kinds = (r: NotificationKind.remind, l: NotificationKind.leaveNow);

ReminderPlan plan(
  List<BusRoute> routes, {
  required DateTime now,
  Iterable<OccurrenceOverride> overrides = const [],
  bool secondReminder = true,
  BusTimes busTimes = const RouteBusTimes(),
}) => planner.plan(
  routes: routes,
  overrides: overrides,
  settings: ReminderSettings(secondReminder: secondReminder),
  now: now,
  busTimes: busTimes,
);

/// "2026-10-09 08:01 remind" lines, the easiest thing to read in a failure.
List<String> lines(ReminderPlan p, {int? take}) => [
  for (final n in p.notifications.take(take ?? p.notifications.length))
    '${dhm(n.fireAt)} ${n.kind.wireName}',
];

/// Lines for one service date.
List<String> linesOn(ReminderPlan p, LocalDate serviceDate) => [
  for (final n in p.notifications)
    if (n.occurrence.serviceDate == serviceDate)
      '${dhm(n.fireAt)} ${n.kind.wireName}',
];

void main() {
  test('the SPEC example: bus 08:20, walk 7, buffer 2, lead 10', () {
    final p = plan([route()], now: tk(friday, 7, 0));
    expect(lines(p, take: 2), [
      '2026-10-09 08:01 remind',
      '2026-10-09 08:11 leaveNow',
    ]);
    final trip = p.notifications.first.occurrence;
    expect(hm(trip.busAt), '08:20');
    // "Hozir chiqing" says the bus is walk + buffer away.
    expect(trip.busAt.difference(trip.leaveAt), const Duration(minutes: 9));
  });

  test('weekdays skip Saturday and Sunday', () {
    final p = plan([
      route(recurrence: const Weekdays()),
    ], now: tk(friday, 7, 0));
    final days = {
      for (final n in p.notifications.take(10))
        n.occurrence.serviceDate.toIso(),
    };
    expect(days, {
      '2026-10-09', // Fri
      '2026-10-12', '2026-10-13', '2026-10-14', '2026-10-15', // Mon–Thu
    });
  });

  group('a bus just after midnight', () {
    test('reminds on the previous evening', () {
      final saturdayOnly = route(busTime: 5, recurrence: Custom({6}));
      final p = plan([saturdayOnly], now: tk(friday, 12, 0));
      expect(lines(p, take: 2), [
        '2026-10-09 23:46 remind',
        '2026-10-09 23:56 leaveNow',
      ]);
      expect(
        p.notifications.first.occurrence.serviceDate,
        LocalDate(2026, 10, 10),
      );
    });

    test('checks the weekday of the bus, not of the reminder', () {
      // Friday's 00:05 bus is already gone at noon; the next one is the
      // following Friday, reminded on Thursday evening.
      final fridayOnly = route(busTime: 5, recurrence: Custom({5}));
      final p = plan([fridayOnly], now: tk(friday, 12, 0));
      expect(linesOn(p, LocalDate(2026, 10, 10)), isEmpty);
      expect(lines(p, take: 1), ['2026-10-15 23:46 remind']);
      expect(
        p.notifications.first.occurrence.serviceDate,
        LocalDate(2026, 10, 16),
      );
    });
  });

  group('saving or opening late', () {
    test('at 08:05 only "Hozir chiqing" is left for today', () {
      final p = plan([route()], now: tk(friday, 8, 5));
      expect(linesOn(p, friday), ['2026-10-09 08:11 leaveNow']);
      expect(linesOn(p, friday.addDays(1)), [
        '2026-10-10 08:01 remind',
        '2026-10-10 08:11 leaveNow',
      ]);
    });

    test('at 08:15 nothing is left for today', () {
      final p = plan([route()], now: tk(friday, 8, 15));
      expect(linesOn(p, friday), isEmpty);
      expect(lines(p, take: 1), ['2026-10-10 08:01 remind']);
    });

    test('a reminder less than 5 seconds away is skipped', () {
      expect(linesOn(plan([route()], now: tk(friday, 8, 0, 56)), friday), [
        '2026-10-09 08:11 leaveNow',
      ]);
      expect(linesOn(plan([route()], now: tk(friday, 8, 0, 54)), friday), [
        '2026-10-09 08:01 remind',
        '2026-10-09 08:11 leaveNow',
      ]);
    });
  });

  test('second reminder off: only the first one', () {
    final p = plan([route()], now: tk(friday, 7, 0), secondReminder: false);
    expect(p.notifications.map((n) => n.kind).toSet(), {kinds.r});
    expect(p.notifications, hasLength(ReminderPlanner.horizonDays));
  });

  test('plans 28 days of trips, today included', () {
    final p = plan([route()], now: tk(friday, 7, 0));
    final dates = p.notifications.map((n) => n.occurrence.serviceDate).toSet();
    expect(dates, hasLength(28));
    expect(dates.first, friday);
    expect(dates.last, friday.addDays(27));
  });

  test('paused and archived routes schedule nothing', () {
    final p = plan([
      route(id: 1, paused: true),
      route(id: 2, archivedAt: DateTime.utc(2026, 10, 1)),
    ], now: tk(friday, 7, 0));
    expect(p.notifications, isEmpty);
    expect(p.toArchive, isEmpty);
  });

  group('once', () {
    final wednesday = LocalDate(2026, 10, 14);

    test('reminds on its date only', () {
      final p = plan([
        route(recurrence: Once(wednesday)),
      ], now: tk(friday, 7, 0));
      expect(lines(p), [
        '2026-10-14 08:01 remind',
        '2026-10-14 08:11 leaveNow',
      ]);
      expect(p.toArchive, isEmpty);
    });

    test('is archived once its bus has gone, paused or not', () {
      final after = tk(wednesday, 8, 20);
      for (final paused in [false, true]) {
        final p = plan([
          route(id: 7, recurrence: Once(wednesday), paused: paused),
        ], now: after);
        expect(p.notifications, isEmpty);
        expect(p.toArchive, [7]);
      }
    });

    test('is not archived while a moved bus is still to come', () {
      final moved = OccurrenceOverride(
        routeId: 7,
        serviceDate: wednesday,
        busShiftMin: 15,
      );
      final p = plan(
        [route(id: 7, recurrence: Once(wednesday))],
        now: tk(wednesday, 8, 25),
        overrides: [moved],
      );
      expect(p.toArchive, isEmpty);
      // The 08:35 bus: remind 08:16 has passed, leave 08:26 is still ahead.
      expect(lines(p), ['2026-10-14 08:26 leaveNow']);
    });

    test('beyond 28 days: nothing yet, not archived', () {
      final p = plan([
        route(recurrence: Once(friday.addDays(40))),
      ], now: tk(friday, 7, 0));
      expect(p.notifications, isEmpty);
      expect(p.toArchive, isEmpty);
    });
  });

  group('overrides on one trip', () {
    test('Chiqdim drops both reminders of that trip only', () {
      final left = OccurrenceOverride(
        routeId: 1,
        serviceDate: friday,
        leftAt: tk(friday, 7, 55),
      );
      final p = plan([route()], now: tk(friday, 7, 56), overrides: [left]);
      expect(linesOn(p, friday), isEmpty);
      expect(linesOn(p, friday.addDays(1)), hasLength(2));
    });

    test('Keyingi avtobus moves both reminders by the interval', () {
      final moved = OccurrenceOverride(
        routeId: 1,
        serviceDate: friday,
        busShiftMin: 15,
      );
      final p = plan([route()], now: tk(friday, 8, 2), overrides: [moved]);
      expect(linesOn(p, friday), [
        '2026-10-09 08:16 remind',
        '2026-10-09 08:26 leaveNow',
      ]);
    });

    test('a skipped trip has no reminders', () {
      final skipped = OccurrenceOverride(
        routeId: 1,
        serviceDate: friday,
        skipped: true,
      );
      final p = plan([route()], now: tk(friday, 7, 0), overrides: [skipped]);
      expect(linesOn(p, friday), isEmpty);
    });

    test('an override for another route changes nothing', () {
      final other = OccurrenceOverride(
        routeId: 2,
        serviceDate: friday,
        skipped: true,
      );
      final p = plan([route()], now: tk(friday, 7, 0), overrides: [other]);
      expect(linesOn(p, friday), hasLength(2));
    });
  });

  test('stops at 400 notifications, keeping the earliest', () {
    final many = [
      for (var id = 1; id <= 15; id++) route(id: id, busTime: 400 + id),
    ];
    final p = plan(many, now: tk(friday, 5, 0));
    expect(p.notifications, hasLength(ReminderPlanner.maxNotifications));
    final times = p.notifications.map((n) => n.fireAt).toList();
    expect(times, orderedEquals([...times]..sort()));
    expect(p.notifications.first.occurrence.serviceDate, friday);
  });

  test('ids are unique across a full plan', () {
    final many = [
      for (var id = 1; id <= 7; id++) route(id: id, busTime: 300 + 60 * id),
    ];
    final p = plan(many, now: tk(friday, 4, 0));
    final ids = p.notifications.map((n) => n.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('is deterministic, whatever the order of the routes', () {
    final routes = [
      route(id: 1),
      route(id: 2, busTime: 8 * 60 + 20, walkMin: 7), // same times as 1
      route(id: 3, busTime: 18 * 60, recurrence: const Weekdays()),
    ];
    final now = tk(friday, 7, 0);
    final a = plan(routes, now: now);
    final b = plan(routes.reversed.toList(), now: now);
    expect(
      b.notifications.map((n) => n.id),
      orderedEquals(a.notifications.map((n) => n.id)),
    );
  });

  test('the same instant gives the same plan in any DateTime zone', () {
    final now = tk(friday, 7, 0);
    expect(
      lines(plan([route()], now: now.toLocal())),
      lines(plan([route()], now: now)),
    );
  });

  test('bus times come from BusTimes, so a live feed can replace them', () {
    final p = plan([route()], now: tk(friday, 7, 0), busTimes: _LiveBusTimes());
    expect(linesOn(p, friday), [
      '2026-10-09 08:06 remind',
      '2026-10-09 08:16 leaveNow',
    ]);
    expect(linesOn(p, friday.addDays(1)), isEmpty); // no bus that day
  });
}

/// Friday's bus 5 minutes late, no bus on Saturday, the saved time after.
class _LiveBusTimes implements BusTimes {
  @override
  int? busTime(BusRoute route, LocalDate serviceDate) =>
      switch (serviceDate.weekday) {
        DateTime.friday => route.busTime + 5,
        DateTime.saturday => null,
        _ => route.busTime,
      };
}
