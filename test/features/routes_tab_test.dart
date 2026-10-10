import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

Future<TestServices> openRoutes(WidgetTester tester) async {
  final t = await TestServices.create(clock: Clock.fixed(tk(friday, 7, 0)));
  addTearDown(t.close);
  await t.skipOnboarding();
  await t.services.routes.save(route(id: 0), now: tk(friday, 7, 0));
  await t.services.scheduler.reconcile('test');
  tester.view.physicalSize = const Size(390 * 3, 900 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(t.app());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Yoʻnalishlar'));
  await tester.pumpAndSettle();
  return t;
}

void main() {
  appTest('the switch pauses a route and drops its reminders', (tester) async {
    final t = await openRoutes(tester);
    expect(find.text('Har kuni · Novza'), findsOneWidget);
    expect(t.gateway.scheduled, isNotEmpty);

    await tester.tap(find.bySemanticsLabel('Eslatmalar: Uy → Ish'));
    await tester.pumpAndSettle();
    expect((await t.services.routes.byId(1))!.paused, isTrue);
    expect(t.gateway.scheduled, isEmpty);

    await tester.tap(find.bySemanticsLabel('Eslatmalar: Uy → Ish'));
    await tester.pumpAndSettle();
    expect((await t.services.routes.byId(1))!.paused, isFalse);
    expect(t.gateway.scheduled, isNotEmpty);
  });

  appTest('long-press deletes after asking', (tester) async {
    final t = await openRoutes(tester);
    await tester.longPress(find.text('Uy → Ish'));
    await tester.pumpAndSettle();
    expect(find.text('Yoʻnalishni oʻchirasizmi?'), findsOneWidget);

    await tester.tap(find.text('Bekor qilish'));
    await tester.pumpAndSettle();
    expect(await t.services.routes.current(), hasLength(1));

    await tester.longPress(find.text('Uy → Ish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oʻchirish'));
    await tester.pumpAndSettle();
    expect(await t.services.routes.current(), isEmpty);
    expect(t.gateway.scheduled, isEmpty);
    expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
  });

  appTest('a tap opens the route in the wizard', (tester) async {
    await openRoutes(tester);
    await tester.tap(find.text('Uy → Ish'));
    await tester.pumpAndSettle();
    expect(find.text('Yoʻnalishni tahrirlash · 1 / 3'), findsOneWidget);
  });
}
