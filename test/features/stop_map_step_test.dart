import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/app.dart';
import 'package:vaqtida/core/di/providers.dart';
import 'package:vaqtida/core/router/app_router.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';
import 'package:vaqtida/domain/model/stop.dart';
import 'package:vaqtida/features/route_wizard/stop_map/stop_map.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

/// Step 1 with the map (docs/SPEC.md §7) on a fake map: what the step gives
/// the map and what a tap on it does. MapKit itself runs only on a phone.
class FakeStopMap extends StatelessWidget {
  const FakeStopMap(this.props, this.stops, {super.key});

  final StopMapProps props;
  final List<Stop> stops;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF223322),
    child: Align(
      alignment: const Alignment(0, -0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'map ${props.chosen?.id ?? '-'} ${props.night ? 'night' : 'day'}',
          ),
          for (final s in stops)
            TextButton(
              onPressed: () => props.onPick(s),
              child: Text('marker ${s.id}'),
            ),
          TextButton(
            onPressed: () => props.onNightChanged(!props.night),
            child: const Text('day/night'),
          ),
        ],
      ),
    ),
  );
}

const _stops = [
  Stop(
    id: 'osm:n1',
    nameUz: 'Novza',
    nameRu: 'Новза',
    towardsUz: 'Chorsu',
    lat: 41.29,
    lng: 69.22,
    buses: ['51', '67'],
  ),
  Stop(
    id: 'osm:n2',
    nameUz: 'Chilonzor bozori',
    nameRu: 'Чиланзарский рынок',
    lat: 41.28,
    lng: 69.21,
    buses: ['8'],
  ),
];

Future<TestServices> openWizard(
  WidgetTester tester, {
  bool notifications = true,
  bool onboarded = true,
  bool openNew = true,
}) async {
  final t = await TestServices.create();
  addTearDown(t.close);
  t.gateway.notificationsAllowed = notifications;
  await t.services.stops.seedIfNewer(
    const StopsAsset(dataVersion: 1, stops: _stops),
  );
  if (onboarded) await t.skipOnboarding();
  tester.view.physicalSize = const Size(390 * 3, 900 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    t.app(
      overrides: [
        stopMapBuilderProvider.overrideWithValue(
          (props) => FakeStopMap(props, _stops),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  if (onboarded && openNew) await tap(tester, 'Yoʻnalish qoʻshish');
  return t;
}

Future<void> tap(WidgetTester tester, String text) async {
  final target = find.text(text).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

bool keyingiEnabled(WidgetTester tester) =>
    tester
        .widget<InkWell>(
          find.ancestor(
            of: find.text('Keyingi'),
            matching: find.byType(InkWell),
          ),
        )
        .onTap !=
    null;

void main() {
  appTest('a marker picks the stop; the panel offers its buses', (
    tester,
  ) async {
    await openWizard(tester);
    expect(find.text('map - night'), findsOneWidget);
    expect(
      find.text('Bekatni xaritadan bosing yoki nomini qidiring.'),
      findsOneWidget,
    );
    expect(keyingiEnabled(tester), isFalse);

    await tap(tester, 'marker osm:n1');
    expect(find.text('map osm:n1 night'), findsOneWidget);
    expect(find.text('Chorsu tomon'), findsOneWidget);
    expect(find.text('Novza bekatidan oʻtadigan avtobuslar'), findsOneWidget);
    expect(find.text('Yoʻnalish nomi'), findsOneWidget);
    expect(keyingiEnabled(tester), isFalse); // two buses: pick one

    await tap(tester, '67');
    expect(keyingiEnabled(tester), isTrue);

    // Another marker replaces the stop and its buses.
    await tap(tester, 'marker osm:n2');
    expect(find.text('map osm:n2 night'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('67'), findsNothing);
  });

  appTest('a search result is picked and the map follows it', (tester) async {
    await openWizard(tester);
    await tester.enterText(find.byType(TextField).first, 'chil');
    await tester.pumpAndSettle();
    // Typing hides the panel and lists the results over the map.
    expect(find.text('Yoʻnalish nomi'), findsNothing);
    expect(find.text('Bekatlar: © OpenStreetMap'), findsOneWidget);

    await tap(tester, 'Chilonzor bozori');
    expect(find.text('map osm:n2 night'), findsOneWidget);
    expect(
      find.text('Chilonzor bozori bekatidan oʻtadigan avtobuslar'),
      findsOneWidget,
    );
    expect(keyingiEnabled(tester), isTrue); // its only bus is chosen
  });

  appTest('day or night is remembered', (tester) async {
    final t = await openWizard(tester);
    await tap(tester, 'day/night');
    expect(find.text('map - day'), findsOneWidget);
    expect((await t.storedSettings()).mapNight, isFalse);
  });

  appTest('"Roʻyxatda yoʻq" leaves the map for the typed form', (tester) async {
    await openWizard(tester);
    await tap(tester, 'Roʻyxatda yoʻq? Oʻzingiz yozing');
    expect(find.textContaining('map '), findsNothing);
    expect(find.text('Bekat nomi'), findsOneWidget);
  });

  appTest('Ruxsatlar offers location as an optional card', (tester) async {
    final t = await openWizard(tester, onboarded: false);
    await tap(tester, 'Roʻyxatdan oʻtmasdan boshlash');
    expect(
      find.text('Xaritada yaqin bekatlarni koʻrsatish uchun.'),
      findsOneWidget,
    );
    expect(find.text('Berildi'), findsNWidgets(2));

    await tap(tester, 'Ruxsat berish');
    expect(t.system.locationAllowed, isTrue);
    // The map will not ask by itself any more.
    expect((await t.storedSettings()).locationAsked, isTrue);
    expect(find.text('Berildi'), findsNWidgets(3));
  });
  appTest('editing opens without the map; "Boshqa bekat" brings it', (
    tester,
  ) async {
    final t = await openWizard(tester, onboarded: true, openNew: false);
    final id = await t.services.routes.save(
      route(id: 0, stopId: 'osm:n1', stopName: 'Novza', busNumber: '67'),
      now: tk(friday, 7, 0),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(VaqtidaApp)),
    );
    unawaited(container.read(routerProvider).push(AppRoutes.editRoute(id)));
    await tester.pumpAndSettle();

    // No map: changing only the time never loads MapKit.
    expect(find.textContaining('map '), findsNothing);
    expect(find.text('Novza bekatidan oʻtadigan avtobuslar'), findsOneWidget);

    await tap(tester, 'Boshqa bekat');
    expect(find.text('map osm:n1 night'), findsOneWidget); // at its stop
    expect(find.text('Novza bekatidan oʻtadigan avtobuslar'), findsOneWidget);
    expect(find.text('Yoʻnalish nomi'), findsOneWidget); // the panel
  });

  group('location when the map opens', () {
    test('already allowed: shown, nothing asked', () async {
      final system = FakeSystemInfo()..locationAllowed = true;
      var marked = 0;
      final shown = await StopMapLocation.onOpen(
        system: system,
        askedBefore: false,
        markAsked: () async => marked++,
      );
      expect((shown, system.locationRequests, marked), (true, 0, 0));
    });

    test('the first opening asks once and remembers it', () async {
      final system = FakeSystemInfo()..grantLocationOnRequest = false;
      var marked = 0;
      final shown = await StopMapLocation.onOpen(
        system: system,
        askedBefore: false,
        markAsked: () async => marked++,
      );
      expect((shown, system.locationRequests, marked), (false, 1, 1));
    });

    test('once asked, only the locate button asks again', () async {
      final system = FakeSystemInfo();
      final shown = await StopMapLocation.onOpen(
        system: system,
        askedBefore: true,
        markAsked: () async => fail('asked twice'),
      );
      expect((shown, system.locationRequests), (false, 0));
    });
  });
}
