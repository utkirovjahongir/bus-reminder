import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';
import 'package:vaqtida/domain/model/route_pattern.dart';
import 'package:vaqtida/domain/model/stop.dart';
import 'package:vaqtida/domain/model/tap.dart';
import 'package:vaqtida/domain/planner/notification_ids.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

void main() {
  late TestServices t;
  late DateTime now;
  late int routeId;

  setUp(() async {
    now = tk(friday, 8, 2);
    t = await TestServices.create(clock: Clock(() => now));
    routeId = await t.services.routes.save(route(id: 0), now: now);
    await t.services.scheduler.reconcile('start');
  });
  tearDown(() => t.close());

  int idOf(NotificationKind kind, {int day = 0}) =>
      NotificationIds.of(routeId, friday.addDays(day), kind);

  NotificationEvent press(String button) => NotificationEvent(
    id: idOf(NotificationKind.remind),
    buttonId: button,
    payload: NotificationPayload(
      routeId: routeId,
      serviceDate: friday,
      kind: NotificationKind.remind,
      contentHash: 'x',
    ).encode(),
  );

  test(
    'Chiqdim from the notification: no "Hozir chiqing", a tap kept',
    () async {
      expect(t.gateway.scheduled, contains(idOf(NotificationKind.leaveNow)));
      await t.services.responder.handle(
        press(NotificationButtons.left),
        background: true,
      );

      expect(
        t.gateway.scheduled,
        isNot(contains(idOf(NotificationKind.leaveNow))),
      );
      expect(
        t.gateway.scheduled,
        contains(idOf(NotificationKind.remind, day: 1)),
      );
      final override = (await t.services.overrides.find(routeId, friday))!;
      expect(override.leftAt, now);
      final tap = (await t.services.taps.all()).single;
      expect(tap.kind, TapKind.left);
      expect(tap.source, TapSource.notification);
      expect(hm(tap.scheduledBusAt!), '08:20');
    },
  );

  test('Keyingi avtobus: the 08:35 bus, reminders moved, told so', () async {
    await t.services.responder.handle(
      press(NotificationButtons.nextBus),
      background: true,
    );
    expect((await t.services.overrides.find(routeId, friday))!.busShiftMin, 15);
    final (remind, _) = t.gateway.scheduled[idOf(NotificationKind.remind)]!;
    final (leave, _) = t.gateway.scheduled[idOf(NotificationKind.leaveNow)]!;
    expect(hm(remind.fireAt), '08:16');
    expect(hm(leave.fireAt), '08:26');
    expect(
      t.gateway.shown.single.body,
      '51-avtobus 08:35 da. 08:26 da chiqing.',
    );
  });

  test('a tap on the body only logs (the app opens on Home)', () async {
    final before = Map.of(t.gateway.scheduled);
    await t.services.responder.handle(
      NotificationEvent(id: 1, payload: press('x').payload),
      background: false,
    );
    expect(t.gateway.scheduled.keys, before.keys);
    expect(await t.services.taps.all(), isEmpty);
  });

  test('a deleted route is reported, nothing else happens', () async {
    await t.services.routes.delete(routeId);
    await t.services.responder.handle(
      press(NotificationButtons.left),
      background: true,
    );
    expect(t.log.lines.last, 'fon: #$routeId yoʻnalish topilmadi');
    expect(await t.services.taps.all(), isEmpty);
  });

  test('Avtobus oʻtdi from Home is recorded with the expected time', () async {
    final trip = (await t.services.trips.trip(routeId, friday))!;
    now = tk(friday, 8, 23);
    await t.services.trips.busPassed(trip, source: TapSource.home);
    final tap = (await t.services.taps.all()).single;
    expect(tap.kind, TapKind.busPassed);
    expect(tap.at, tk(friday, 8, 23));
    expect(tap.scheduledBusAt, tk(friday, 8, 20));
    expect(tap.patternId, isNull); // a typed stop: no pattern
  });

  test("a tap carries the route's pattern, saved or found", () async {
    await t.services.stops.seedIfNewer(
      StopsAsset(
        dataVersion: 3,
        stops: [
          for (final id in ['a', 'b'])
            Stop(
              id: id,
              nameUz: id,
              nameRu: id,
              lat: 41.3,
              lng: 69.2,
              buses: const ['51'],
            ),
        ],
        patterns: [
          RoutePattern(
            id: 'osm:r1',
            ref: '51',
            fromUz: 'a',
            fromRu: 'a',
            toUz: 'b',
            toRu: 'b',
            stopIds: const ['a', 'b'],
            segmentMetres: const [400],
          ),
        ],
      ),
    );
    // Saved before patterns existed: found from its stop and bus.
    final old = await t.services.routes.save(
      route(id: 0, stopId: 'a'),
      now: now,
    );
    final trip = (await t.services.trips.trip(old, friday))!;
    await t.services.trips.busPassed(trip, source: TapSource.home);
    expect((await t.services.taps.all()).last.patternId, 'osm:r1');
  });
}
