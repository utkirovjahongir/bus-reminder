import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';
import 'package:vaqtida/domain/model/route_pattern.dart';
import 'package:vaqtida/domain/model/stop.dart';
import 'package:vaqtida/domain/model/tap.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

/// Diagnostika → Yoʻl yozish (docs/SPEC.md §10, Ride recording).
void main() {
  Future<TestServices> openRide(
    WidgetTester tester, {
    bool withRoute = true,
  }) async {
    final t = await TestServices.create();
    addTearDown(t.close);
    await t.skipOnboarding();
    await t.services.stops.seedIfNewer(
      StopsAsset(
        dataVersion: 3,
        stops: [
          for (final (id, name) in [
            ('a', 'Beruniy'),
            ('b', 'Sagʻbon'),
            ('c', 'Qoraqamish'),
          ])
            Stop(
              id: id,
              nameUz: name,
              nameRu: name,
              lat: 41.3,
              lng: 69.2,
              buses: const ['87'],
            ),
        ],
        patterns: [
          RoutePattern(
            id: 'r1',
            ref: '87',
            fromUz: 'Beruniy',
            fromRu: 'Beruniy',
            toUz: 'Qoraqamish 2/4',
            toRu: 'Qoraqamish 2/4',
            stopIds: const ['a', 'b', 'c'],
            segmentMetres: const [700, 900],
          ),
        ],
      ),
    );
    if (withRoute) {
      await t.services.routes.save(
        route(id: 0, name: 'Ishga', stopId: 'a', busNumber: '87'),
        now: tk(friday, 7, 0),
      );
    }
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(t.app());
    await tester.pumpAndSettle();
    for (final label in [
      'Sozlamalar',
      'Ilova haqida',
      'Diagnostika',
      'Yoʻlni yozish',
    ]) {
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    return t;
  }

  appTest('each stop tapped is kept as a ride tap with its pattern', (
    tester,
  ) async {
    final t = await openRide(tester);
    expect(find.text('Yoʻl yozish'), findsOneWidget);
    await tester.tap(find.textContaining('Qoraqamish 2/4 tomon'));
    await tester.pumpAndSettle();
    expect(find.text('YOZILDI: 0'), findsOneWidget);
    // Boards at Beruniy: the line from there on.
    expect(find.text('Beruniy'), findsOneWidget);
    expect(find.text('Sagʻbon'), findsOneWidget);

    await tester.tap(find.text('Shu yerda').first);
    await tester.pumpAndSettle();
    expect(find.text('YOZILDI: 1'), findsOneWidget);
    expect(find.text('Shu yerda'), findsNWidgets(2));

    final tap = (await t.services.taps.all()).single;
    expect(tap.source, TapSource.ride);
    expect(tap.kind, TapKind.busPassed);
    expect((tap.stopId, tap.patternId, tap.busNumber), ('a', 'r1', '87'));
    expect(tap.stopName, 'Beruniy');
  });

  appTest('without a route on a known pattern there is nothing to record', (
    tester,
  ) async {
    await openRide(tester, withRoute: false);
    expect(
      find.textContaining('yoʻnalishi maʼlum yoʻnalish yoʻq'),
      findsOneWidget,
    );
  });
}
