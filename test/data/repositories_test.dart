import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/l10n/app_language.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';
import 'package:vaqtida/domain/model/occurrence.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/model/route_pattern.dart';
import 'package:vaqtida/domain/model/stop.dart';
import 'package:vaqtida/domain/model/tap.dart';
import 'package:vaqtida/domain/time/local_date.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

typedef BusRouteArgs = ({String? stopId, String? towards, String? patternId});

void main() {
  late TestServices t;
  final now = tk(friday, 7, 0);

  setUp(() async => t = await TestServices.create());
  tearDown(() => t.close());

  group('settings', () {
    test('first run follows the phone, then stays', () async {
      final ru = await TestServices.create(phoneLanguage: 'ru');
      addTearDown(ru.close);
      expect(ru.settings.language, AppLanguage.ru);
      expect(ru.settings.defaultLeadMin, 10);
      expect(ru.settings.defaultBufferMin, 2);
      // A later load with another phone language keeps the stored choice.
      final again = await ru.services.settings.load(deviceLanguageCode: 'uz');
      expect(again.language, AppLanguage.ru);
    });

    test('saves what the user changes', () async {
      final repo = t.services.settings;
      await repo.save(
        t.settings.copyWith(
          language: AppLanguage.ru,
          sound: false,
          secondReminder: false,
          onboardingDone: true,
          defaultLeadMin: 15,
          scheduleMode: ScheduleMode.alarmClock,
        ),
      );
      final back = await repo.load(deviceLanguageCode: 'uz');
      expect(back.language, AppLanguage.ru);
      expect(back.sound, isFalse);
      expect(back.secondReminder, isFalse);
      expect(back.onboardingDone, isTrue);
      expect(back.defaultLeadMin, 15);
      expect(back.scheduleMode, ScheduleMode.alarmClock);
    });

    test('defaults stay inside the stepper ranges', () {
      final s = t.settings.copyWith(defaultLeadMin: 99, defaultBufferMin: -3);
      expect(s.defaultLeadMin, 30);
      expect(s.defaultBufferMin, 0);
    });
  });

  group('routes', () {
    test('insert, read back, update', () async {
      final repo = t.services.routes;
      final id = await repo.save(
        route(id: 0, recurrence: Custom({1, 3, 5}), intervalMin: 12),
        now: now,
      );
      expect(id, greaterThan(0));
      final saved = (await repo.byId(id))!;
      expect(saved.name, 'Uy → Ish');
      expect(saved.recurrence, Custom({1, 3, 5}));
      expect(saved.intervalMin, 12);
      expect(saved.busTime, 8 * 60 + 20);

      await repo.save(
        route(id: id, busTime: 9 * 60, name: '  Ish  '),
        now: now,
      );
      final updated = (await repo.byId(id))!;
      expect(updated.busTime, 9 * 60);
      expect(updated.name, 'Ish');
      expect(await repo.current(), hasLength(1));
    });

    test('pause, archive, restore', () async {
      final repo = t.services.routes;
      final id = await repo.save(
        route(id: 0, recurrence: Once(friday)),
        now: now,
      );
      await repo.setPaused(id, true, now: now);
      expect((await repo.byId(id))!.paused, isTrue);

      await repo.archive([id], now: now);
      expect(await repo.current(), isEmpty);
      expect((await repo.watchArchived().first).single.id, id);

      final wednesday = LocalDate(2026, 10, 14);
      await repo.restore(id, wednesday, now: now);
      final back = (await repo.byId(id))!;
      expect(back.archivedAt, isNull);
      expect(back.paused, isFalse);
      expect(back.recurrence, Once(wednesday));
    });

    test(
      'deleting a route deletes its trip overrides, keeps its taps',
      () async {
        final id = await t.services.routes.save(route(id: 0), now: now);
        await t.services.overrides.save(
          OccurrenceOverride(routeId: id, serviceDate: friday, busShiftMin: 15),
        );
        await t.services.taps.add(
          Tap(
            kind: TapKind.busPassed,
            at: now,
            routeId: id,
            stopName: 'Novza',
            busNumber: '51',
            source: TapSource.home,
          ),
        );
        await t.services.routes.delete(id);
        expect(await t.services.overrides.find(id, friday), isNull);
        expect(await t.services.taps.all(), hasLength(1));
      },
    );
  });

  group('overrides', () {
    test('one per trip, replaced on save, cleaned up by date', () async {
      final id = await t.services.routes.save(route(id: 0), now: now);
      final repo = t.services.overrides;
      await repo.save(
        OccurrenceOverride(routeId: id, serviceDate: friday, busShiftMin: 15),
      );
      await repo.save(
        OccurrenceOverride(
          routeId: id,
          serviceDate: friday,
          busShiftMin: 30,
          leftAt: now,
        ),
      );
      final found = (await repo.find(id, friday))!;
      expect(found.busShiftMin, 30);
      expect(found.leftAt, now);

      await repo.save(
        OccurrenceOverride(routeId: id, serviceDate: friday.addDays(-5)),
      );
      expect(await repo.since(friday.addDays(-1)), hasLength(1));
      expect(await repo.deleteBefore(friday.addDays(-2)), 1);
      expect(await repo.since(LocalDate(2000, 1, 1)), hasLength(1));
    });
  });

  test('taps export as CSV with quoting', () async {
    await t.services.taps.add(
      Tap(
        kind: TapKind.left,
        at: tk(friday, 8, 4),
        routeId: 7,
        serviceDate: friday,
        stopName: 'Bozor, "Eski"',
        busNumber: '51',
        scheduledBusAt: tk(friday, 8, 20),
        source: TapSource.notification,
      ),
    );
    final csv = await t.services.taps.csv();
    final [header, row, end] = csv.split('\n');
    expect(header, startsWith('id,kind,at,'));
    expect(
      row,
      '1,left,2026-10-09T03:04:00.000Z,7,2026-10-09,,"Bozor, ""Eski""",51,'
      '2026-10-09T03:20:00.000Z,notification,',
    );
    expect(end, isEmpty);
  });

  group('patterns', () {
    Stop stop(String id, String name) => Stop(
      id: id,
      nameUz: name,
      nameRu: name,
      lat: 41.3,
      lng: 69.2,
      buses: const ['87'],
    );
    RoutePattern pattern(
      String id,
      String to,
      List<String> stops, {
      String ref = '87',
    }) => RoutePattern(
      id: id,
      ref: ref,
      fromUz: stops.first,
      fromRu: stops.first,
      toUz: to,
      toRu: to,
      stopIds: stops,
      segmentMetres: [for (var i = 1; i < stops.length; i++) 500],
    );

    // 87 both ways through b; 87 ends at a on the way back; a short 87
    // to Qoraqamish; 17T elsewhere.
    final asset = StopsAsset(
      dataVersion: 3,
      stops: [
        stop('a', 'Beruniy'),
        stop('b', 'Sagʻbon'),
        stop('c', 'Qoraqamish'),
        stop('d', 'Chilonzor'),
      ],
      patterns: [
        pattern('r1', 'Qoraqamish 2/4', ['a', 'b', 'c']),
        pattern('r2', 'Chilonzor 30', ['c', 'b', 'a']),
        pattern('r3', 'Qoraqamish 2/4', ['b', 'c']),
        pattern('r4', 'Chilonzor', ['a', 'd'], ref: '17T'),
      ],
      replacedIds: const {'old-a': 'a'},
    );

    setUp(() => t.services.stops.seedIfNewer(asset));

    test('seeding stores them with the stops', () async {
      final repo = t.services.patterns;
      expect(await repo.count(), 4);
      final r1 = (await repo.byId('r1'))!;
      expect(r1.stopIds, ['a', 'b', 'c']);
      expect(r1.metresBetween(0, 2), 1000);
      await t.services.stops.seedIfNewer(
        StopsAsset(dataVersion: 4, stops: asset.stops),
      );
      expect(await repo.count(), 0); // replaced, not added to
    });

    test('at a stop: every pattern of the bus there; refs in Latin', () async {
      final repo = t.services.patterns;
      List<String> ids(List<RoutePattern> p) =>
          [for (final x in p) x.id]..sort();
      expect(ids(await repo.at('b', '87')), ['r1', 'r2', 'r3']);
      expect(ids(await repo.at('a', '17т')), ['r4']);
      expect(await repo.at('d', '87'), isEmpty);
    });

    test('directions: none at a terminus, one per end', () async {
      final repo = t.services.patterns;
      // r2 only ends at a: nobody rides on from there.
      expect([for (final p in await repo.choices('a', '87')) p.id], ['r1']);
      // r1 wins over the shorter r3 going the same way; sorted by name.
      expect(
        [for (final p in await repo.choices('b', '87')) p.id],
        ['r2', 'r1'],
      );
    });

    test('a route\'s pattern: saved, or found again', () async {
      final repo = t.services.patterns;
      Future<String?> of(BusRouteArgs a) async => (await repo.forRoute(
        route(
          id: 1,
          busNumber: '87',
          stopId: a.stopId,
          stopTowards: a.towards,
          patternId: a.patternId,
        ),
      ))?.id;
      expect(await of((stopId: 'b', towards: null, patternId: 'r3')), 'r3');
      // Gone from the data: found again from the stop.
      expect(await of((stopId: 'a', towards: null, patternId: 'gone')), 'r1');
      // Both ways at b: the stop's own direction settles it, else unknown.
      expect(
        await of((stopId: 'b', towards: 'Chilonzor 30', patternId: null)),
        'r2',
      );
      expect(await of((stopId: 'b', towards: null, patternId: null)), isNull);
      expect(await of((stopId: null, towards: null, patternId: null)), isNull);
      // A replaced stop id still finds its pattern, and its stop.
      expect(await of((stopId: 'old-a', towards: null, patternId: null)), 'r1');
      expect((await t.services.stops.byId('old-a'))?.id, 'a');
    });
  });

  group('stops', () {
    Stop stop(String id, String uz, String ru, [String? towards]) => Stop(
      id: id,
      nameUz: uz,
      nameRu: ru,
      towardsUz: towards,
      lat: 41.3,
      lng: 69.2,
      buses: const ['51', '67'],
    );

    final asset = StopsAsset(
      dataVersion: 1,
      stops: [
        stop('a', 'Novza', 'Новза', 'Chorsu'),
        stop('b', 'Novza', 'Новза', 'Sergeli'),
        stop('c', 'Gʻafur Gʻulom', 'Гафур Гулом'),
        stop('d', 'Chilonzor bozori', 'Чиланзарский рынок'),
      ],
    );

    test('seeds once per data version', () async {
      final repo = t.services.stops;
      expect(await repo.seedIfNewer(asset), isTrue);
      expect(await repo.count(), 4);
      expect(await repo.seedIfNewer(asset), isFalse);

      final next = StopsAsset(dataVersion: 2, stops: [asset.stops.first]);
      expect(await repo.seedIfNewer(next), isTrue);
      expect(await repo.count(), 1);
      expect(
        await repo.seedIfNewer(const StopsAsset(dataVersion: 0, stops: [])),
        isFalse,
      );
    });

    test(
      'finds by word prefix in either script, both sides of a road',
      () async {
        final repo = t.services.stops;
        await repo.seedIfNewer(asset);
        List<String> ids(List<Stop> s) => [for (final x in s) x.id]..sort();

        expect(ids(await repo.search('nov')), ['a', 'b']);
        expect(ids(await repo.search('НОВЗА')), ['a', 'b']);
        expect(ids(await repo.search("g'ulom")), ['c']);
        expect(ids(await repo.search('gaf gul')), ['c']);
        expect(ids(await repo.search('bozor')), ['d']);
        expect(ids(await repo.search('chilanzar')), ['d']); // the Russian name
        expect(await repo.search('ovza'), isEmpty); // not a word start
        expect(await repo.search('  '), isEmpty);

        final a = (await repo.byId('a'))!;
        expect(a.towards('uz'), 'Chorsu');
        expect(a.buses, ['51', '67']);
      },
    );

    test('stops with known buses come first', () async {
      final repo = t.services.stops;
      await repo.seedIfNewer(
        const StopsAsset(
          dataVersion: 1,
          stops: [
            Stop(
              id: 'quiet',
              nameUz: 'Atlas',
              nameRu: 'Атлас',
              lat: 41.3,
              lng: 69.2,
              buses: [],
            ),
            Stop(
              id: 'busy',
              nameUz: 'Atlas bozori',
              nameRu: 'Атлас базар',
              lat: 41.3,
              lng: 69.2,
              buses: ['8'],
            ),
          ],
        ),
      );
      expect(
        [for (final s in await repo.search('atlas')) s.id],
        ['busy', 'quiet'],
      );
    });
  });

  test('data survives closing and reopening the database file', () async {
    final dir = await Directory.systemTemp.createTemp('vaqtida_db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/vaqtida.sqlite');

    final first = await TestServices.create(executor: NativeDatabase(file));
    final id = await first.services.routes.save(route(id: 0), now: now);
    await first.services.settings.save(
      first.settings.copyWith(onboardingDone: true),
    );
    await first.close();

    final second = await TestServices.create(executor: NativeDatabase(file));
    addTearDown(second.close);
    expect((await second.services.routes.byId(id))!.busNumber, '51');
    expect(second.settings.onboardingDone, isTrue);
  });
}
