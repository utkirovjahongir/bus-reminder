import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';
import 'package:vaqtida/domain/live/live_estimate.dart';
import 'package:vaqtida/domain/model/route_pattern.dart';
import 'package:vaqtida/domain/model/stop.dart';
import 'package:vaqtida/domain/model/tap.dart';
import 'package:vaqtida/domain/time/tashkent.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

final monday = friday.addDays(3);

/// The local feed (the user's own taps) through LiveArrivals: no backend,
/// still a "usually" (docs/SPEC.md §10, docs/PLAN.md Phase 8 C).
void main() {
  late TestServices t;
  setUp(() async {
    t = await TestServices.create();
    await t.services.stops.seedIfNewer(
      StopsAsset(
        dataVersion: 3,
        stops: [
          for (final id in ['a', 'b', 'c'])
            Stop(
              id: id,
              nameUz: id,
              nameRu: id,
              lat: 41.3,
              lng: 69.2,
              buses: const ['87'],
            ),
        ],
        patterns: [
          RoutePattern(
            id: 'r1',
            ref: '87',
            fromUz: 'a',
            fromRu: 'a',
            toUz: 'c',
            toRu: 'c',
            stopIds: const ['a', 'b', 'c'],
            segmentMetres: const [800, 800],
          ),
        ],
        replacedIds: const {'old-b': 'b'},
      ),
    );
  });
  tearDown(() => t.close());

  Tap passed(DateTime at, {String stopId = 'b', String? patternId = 'r1'}) =>
      Tap(
        kind: TapKind.busPassed,
        at: at,
        stopId: stopId,
        patternId: patternId,
        stopName: stopId,
        busNumber: '87',
        source: TapSource.home,
      );

  test('three weekdays of own taps at 08:23: usually 08:23', () async {
    // Monday to Wednesday; one of them under a stop id since replaced.
    final days = [monday, monday.addDays(1), monday.addDays(2)];
    for (final (i, day) in days.indexed) {
      await t.services.taps.add(
        passed(Tashkent.at(day, 8 * 60 + 23), stopId: i == 0 ? 'old-b' : 'b'),
      );
    }
    // Taps of another pattern or none take no part.
    await t.services.taps.add(
      passed(Tashkent.at(days.last, 8 * 60 + 40), patternId: null),
    );

    final thursday = monday.addDays(3);
    final out = await t.services.arrivals.forRoute(
      route(id: 1, stopId: 'b', busNumber: '87', patternId: 'r1'),
      Tashkent.at(thursday, 8 * 60),
    );
    expect(out.single.kind, EstimateKind.usually);
    expect(out.single.busAt, Tashkent.at(thursday, 8 * 60 + 23));
  });

  test('no pattern, no estimate: the entered time stays the answer', () async {
    final out = await t.services.arrivals.forRoute(
      route(id: 1, busNumber: '87'), // typed stop
      Tashkent.at(monday, 8 * 60),
    );
    expect(out, isEmpty);
  });
}
