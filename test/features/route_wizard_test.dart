import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/app.dart';
import 'package:vaqtida/core/di/providers.dart';
import 'package:vaqtida/core/router/app_router.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/model/route_pattern.dart';
import 'package:vaqtida/domain/model/stop.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

Future<TestServices> openApp(WidgetTester tester) async {
  final t = await TestServices.create();
  addTearDown(t.close);
  await t.skipOnboarding();
  tester.view.physicalSize = const Size(390 * 3, 900 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(t.app());
  await tester.pumpAndSettle();
  return t;
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// The enabled state of the big bottom button.
bool enabled(WidgetTester tester, String label) =>
    tester
        .widget<InkWell>(
          find.ancestor(of: find.text(label), matching: find.byType(InkWell)),
        )
        .onTap !=
    null;

Future<void> typeInto(WidgetTester tester, String hint, String text) async {
  final field = find.widgetWithText(TextField, hint);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

void main() {
  appTest('a typed stop, walk 8, time picked: saved and scheduled', (
    tester,
  ) async {
    final t = await openApp(tester);
    await tapText(tester, 'Yoʻnalish qoʻshish');
    expect(find.text('Yangi yoʻnalish · 1 / 3'), findsOneWidget);
    expect(
      find.textContaining('Bekatlar roʻyxati hali tayyor emas'),
      findsOneWidget,
    );
    expect(enabled(tester, 'Keyingi'), isFalse);

    await tapText(tester, 'Roʻyxatda yoʻq? Oʻzingiz yozing');
    await typeInto(tester, 'Masalan, Novza', 'Novza');
    await typeInto(tester, 'Masalan, 51', '51');
    expect(enabled(tester, 'Keyingi'), isTrue);
    await tapText(tester, 'Keyingi');

    expect(find.text('Yurish vaqti'), findsOneWidget);
    expect(
      find.text('Uydan Novza bekatigacha necha daqiqa yurasiz?'),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsLabel('Koʻpaytirish'));
    await tester.pumpAndSettle();
    expect(find.text('8'), findsOneWidget);
    // Bus 08:20 in the example: leave 08:10, remind 08:00.
    expect(find.text('08:10'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    await tapText(tester, 'Keyingi');

    expect(find.text('Vaqt va takrorlash'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget); // ghost digits: no time yet
    expect(enabled(tester, 'Saqlash'), isFalse);
    await tapText(tester, 'Vaqtni tanlash');
    await tapText(tester, 'Tayyor'); // the picker opens on 08:00
    expect(find.text('08:00'), findsOneWidget);
    expect(
      find.textContaining(
        'Har ish kuni soat 07:40 da eslatamiz, 07:50 da chiqasiz',
      ),
      findsOneWidget,
    );

    await tapText(tester, 'Saqlash');
    expect(find.text('Vaqt va takrorlash'), findsNothing); // back on the tabs
    expect(find.text('Asosiy'), findsOneWidget);

    final saved = (await t.services.routes.current()).single;
    expect(saved.name, 'Novza · 51');
    expect(saved.stopId, isNull);
    expect((saved.walkMin, saved.busTime), (8, 8 * 60));
    expect(saved.recurrence, const Weekdays());
    expect(t.gateway.scheduled, isNotEmpty); // reconciled on save
  });

  appTest('a stop from the list gives its buses as chips', (tester) async {
    final t = await openApp(tester);
    await t.services.stops.seedIfNewer(
      const StopsAsset(
        dataVersion: 1,
        stops: [
          Stop(
            id: 'osm:n1',
            nameUz: 'Novza',
            nameRu: 'Новза',
            towardsUz: 'Chorsu',
            lat: 41.29,
            lng: 69.22,
            buses: ['51', '67'],
          ),
        ],
      ),
    );
    await tapText(tester, 'Yoʻnalish qoʻshish');
    await typeInto(tester, 'Bekat nomini qidiring', 'нов');
    expect(find.text('Chorsu tomon'), findsOneWidget);
    expect(find.text('Bekatlar: © OpenStreetMap'), findsOneWidget);

    await tapText(tester, 'Novza');
    expect(find.text('Novza bekatidan oʻtadigan avtobuslar'), findsOneWidget);
    expect(enabled(tester, 'Keyingi'), isFalse); // two buses: pick one
    await tapText(tester, '67');
    expect(
      find.textContaining('67-avtobus', findRichText: true),
      findsOneWidget,
    );
    expect(enabled(tester, 'Keyingi'), isTrue);

    await tapText(tester, 'Keyingi');
    await tapText(tester, 'Keyingi');
    await tapText(tester, 'Ish kunlari');
    await tapText(tester, 'Sh'); // Saturday → custom
    expect(find.text('Avtobus vaqtini tanlang.'), findsOneWidget);
    await tapText(tester, 'Vaqtni tanlash');
    await tapText(tester, 'Tayyor');
    expect(find.textContaining('Har dushanba, seshanba'), findsOneWidget);
    await tapText(tester, 'Saqlash');

    final saved = (await t.services.routes.current()).single;
    expect(saved.stopId, 'osm:n1');
    expect(saved.stopTowards, 'Chorsu');
    expect(saved.busNumber, '67');
    expect(saved.recurrence, Custom({1, 2, 3, 4, 5, 6}));
  });

  group('direction', () {
    Stop stop(String id, String name) => Stop(
      id: id,
      nameUz: name,
      nameRu: name,
      lat: 41.3,
      lng: 69.2,
      buses: const ['87'],
    );
    RoutePattern pattern(String id, String to, List<String> stops) =>
        RoutePattern(
          id: id,
          ref: '87',
          fromUz: stops.first,
          fromRu: stops.first,
          toUz: to,
          toRu: to,
          stopIds: stops,
          segmentMetres: [for (var i = 1; i < stops.length; i++) 600],
        );
    final asset = StopsAsset(
      dataVersion: 3,
      stops: [stop('a', 'Beruniy'), stop('b', 'Sagbon'), stop('c', 'Olmos')],
      patterns: [
        pattern('r1', 'Qoraqamish 2/4', ['a', 'b', 'c']),
        pattern('r2', 'Chilonzor 30', ['c', 'b', 'a']),
      ],
    );

    Future<void> pick(WidgetTester tester, String query, String name) async {
      await tapText(tester, 'Yoʻnalish qoʻshish');
      await typeInto(tester, 'Bekat nomini qidiring', query);
      await tapText(tester, name);
    }

    Future<void> finish(WidgetTester tester) async {
      await tapText(tester, 'Keyingi');
      await tapText(tester, 'Keyingi');
      await tapText(tester, 'Vaqtni tanlash');
      await tapText(tester, 'Tayyor');
      await tapText(tester, 'Saqlash');
    }

    appTest('both ways at the stop: the user says which', (tester) async {
      final t = await openApp(tester);
      await t.services.stops.seedIfNewer(asset);
      await pick(tester, 'sag', 'Sagbon');
      expect(find.text('Qaysi tomonga?'), findsOneWidget);
      expect(find.text('Chilonzor 30 tomon'), findsOneWidget);
      expect(
        enabled(tester, 'Keyingi'),
        isFalse,
      ); // the bus alone is not enough
      await tapText(tester, 'Qoraqamish 2/4 tomon');
      expect(enabled(tester, 'Keyingi'), isTrue);
      await finish(tester);
      expect((await t.services.routes.current()).single.patternId, 'r1');
    });

    appTest('one way only (the other ends here): nothing to ask', (
      tester,
    ) async {
      final t = await openApp(tester);
      await t.services.stops.seedIfNewer(asset);
      await pick(tester, 'beru', 'Beruniy');
      expect(find.text('Qaysi tomonga?'), findsNothing);
      expect(enabled(tester, 'Keyingi'), isTrue);
      await finish(tester);
      expect((await t.services.routes.current()).single.patternId, 'r1');
    });
  });

  appTest('editing opens on the saved route and updates it', (tester) async {
    final t = await openApp(tester);
    final id = await t.services.routes.save(
      route(id: 0, name: 'Ish → Uy', busTime: 18 * 60),
      now: tk(friday, 7, 0),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(VaqtidaApp)),
    );
    unawaited(container.read(routerProvider).push(AppRoutes.editRoute(id)));
    await tester.pumpAndSettle();

    expect(find.text('Yoʻnalishni tahrirlash · 1 / 3'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Ish → Uy'), findsOneWidget);
    await tapText(tester, 'Keyingi');
    await tapText(tester, 'Keyingi');
    expect(find.text('18:00'), findsOneWidget);
    await tapText(tester, 'Har kuni');
    await tapText(tester, 'Saqlash');

    final updated = (await t.services.routes.byId(id))!;
    expect(updated.recurrence, const Daily());
    expect(updated.name, 'Ish → Uy');
    expect(await t.services.routes.current(), hasLength(1));
  });

  appTest('back goes one step back, then closes', (tester) async {
    await openApp(tester);
    await tapText(tester, 'Yoʻnalish qoʻshish');
    await tapText(tester, 'Roʻyxatda yoʻq? Oʻzingiz yozing');
    await typeInto(tester, 'Masalan, Novza', 'Novza');
    await typeInto(tester, 'Masalan, 51', '51');
    await tapText(tester, 'Keyingi');
    expect(find.text('Yurish vaqti'), findsOneWidget);

    final back = MaterialLocalizations.of(
      tester.element(find.text('Yurish vaqti')),
    ).backButtonTooltip;
    await tester.tap(find.bySemanticsLabel(back));
    await tester.pumpAndSettle();
    expect(find.text('Bekat va avtobus'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Novza'), findsOneWidget); // kept

    await tester.tap(find.bySemanticsLabel(back));
    await tester.pumpAndSettle();
    expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
  });
}

void unawaited(Future<void>? f) {}
