import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/model/bus_route.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/model/tap.dart';
import 'package:vaqtida/domain/planner/notification_ids.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

/// A clock the test moves.
class Now {
  Now(this.value);

  DateTime value;

  Clock get clock => Clock(() => value);
}

Future<TestServices> openHome(
  WidgetTester tester,
  Now now, {
  List<BusRoute> routes = const [],
  bool exact = true,
  String maker = 'Google',
}) async {
  final t = await TestServices.create(clock: now.clock, exactAllowed: exact);
  addTearDown(t.close);
  t.system.maker = maker;
  await t.skipOnboarding();
  for (final r in routes) {
    await t.services.routes.save(r, now: now.value);
  }
  await t.services.scheduler.reconcile('test');
  tester.view.physicalSize = const Size(390 * 3, 1000 * 3);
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

BusRoute daily({int id = 0, String name = 'Uy → Ish'}) =>
    route(id: id, name: name);

void main() {
  appTest('upcoming: the countdown and the trip, per design 03', (
    tester,
  ) async {
    await openHome(tester, Now(tk(friday, 8, 3)), routes: [daily()]);
    expect(find.text('Juma, 9-oktabr'), findsOneWidget);
    expect(find.text('Xayrli tong'), findsOneWidget);
    expect(find.text('Uy → Ish'), findsOneWidget);
    expect(find.text('Har kuni'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('daqiqadan keyin\nuydan chiqing'), findsOneWidget);
    expect(find.text('08:11'), findsOneWidget);
    expect(find.text('7 daq'), findsOneWidget);
    expect(find.text('08:20'), findsOneWidget);
    expect(find.text('51'), findsOneWidget);
    expect(find.text('Novza bekati'), findsOneWidget);
  });

  appTest('the countdown moves with the clock', (tester) async {
    final now = Now(tk(friday, 8, 3));
    await openHome(tester, now, routes: [daily()]);
    expect(find.text('8'), findsOneWidget);
    now.value = tk(friday, 8, 4);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('7'), findsOneWidget);
    now.value = tk(friday, 8, 11);
    await tester.pump(const Duration(minutes: 7));
    expect(find.text('Hozir'), findsOneWidget);
    expect(find.text('chiqing: avtobus\n9 daqiqada'), findsOneWidget);
  });

  appTest('Chiqdim: on the way, "Hozir chiqing" cancelled, tap kept', (
    tester,
  ) async {
    final t = await openHome(tester, Now(tk(friday, 8, 3)), routes: [daily()]);
    final leaveId = NotificationIds.of(1, friday, NotificationKind.leaveNow);
    expect(t.gateway.scheduled, contains(leaveId));

    await tapText(tester, 'Chiqdim');
    expect(find.text('daqiqada avtobus.\nYoʻldasiz'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    expect(t.gateway.scheduled, isNot(contains(leaveId)));
    final tap = (await t.services.taps.all()).single;
    expect((tap.kind, tap.source), (TapKind.left, TapSource.home));
  });

  appTest('late: orange, Keyingi avtobus moves the trip', (tester) async {
    await openHome(tester, Now(tk(friday, 8, 15)), routes: [daily()]);
    expect(find.text('daqiqada avtobus.\nShoshiling!'), findsOneWidget);
    expect(find.text('Chiqdim'), findsNothing);

    await tapText(tester, 'Keyingi avtobus');
    expect(find.text('51-avtobus 08:35 da. 08:26 da chiqing.'), findsOneWidget);
    expect(find.text('11'), findsOneWidget); // 08:15 → leave 08:26
  });

  appTest('Avtobus oʻtdi is thanked and stored', (tester) async {
    final t = await openHome(tester, Now(tk(friday, 8, 3)), routes: [daily()]);
    await tapText(tester, 'Avtobus oʻtdi');
    expect(find.text('Belgilandi, rahmat.'), findsOneWidget);
    final tap = (await t.services.taps.all()).single;
    expect(tap.kind, TapKind.busPassed);
    expect(tap.scheduledBusAt, tk(friday, 8, 20));
  });

  appTest('later trips: tomorrow, then a weekday', (tester) async {
    await openHome(
      tester,
      Now(tk(friday, 9, 0)),
      routes: [route(id: 0, recurrence: const Weekdays())],
    );
    expect(find.text('08:11'), findsNWidgets(2)); // big and in the facts
    expect(
      find.text('dushanba kuni shu vaqtda\nuydan chiqasiz'),
      findsOneWidget,
    );
  });

  appTest('other routes are listed with their next leave time', (tester) async {
    await openHome(
      tester,
      Now(tk(friday, 7, 0)),
      routes: [
        daily(),
        route(id: 0, name: 'Ish → Uy', busTime: 18 * 60 + 15, busNumber: '67'),
        route(
          id: 0,
          name: 'Shifoxonaga',
          busNumber: '89',
          recurrence: Once(friday.addDays(5)),
          paused: true,
        ),
      ],
    );
    expect(find.text('YOʻNALISHLARIM'), findsOneWidget);
    expect(find.text('Ish → Uy'), findsOneWidget);
    expect(find.text('18:06'), findsOneWidget);
    expect(find.text('chiqish'), findsOneWidget);
    expect(find.text('Shifoxonaga'), findsOneWidget);
    expect(find.text('toʻxtatilgan'), findsOneWidget);
  });

  appTest('banners: exact alarms off, or a battery hint to dismiss', (
    tester,
  ) async {
    await openHome(
      tester,
      Now(tk(friday, 7, 0)),
      routes: [daily()],
      exact: false,
    );
    expect(
      find.text('Eslatma kechikishi mumkin: aniq vaqtli signal oʻchiq.'),
      findsOneWidget,
    );
  });

  appTest('the battery hint can be dismissed', (tester) async {
    await openHome(
      tester,
      Now(tk(friday, 7, 0)),
      routes: [daily()],
      maker: 'Xiaomi',
    );
    expect(
      find.text('Telefon eslatmani toʻxtatib qoʻyishi mumkin.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Yopish'));
    await tester.pumpAndSettle();
    expect(
      find.text('Telefon eslatmani toʻxtatib qoʻyishi mumkin.'),
      findsNothing,
    );
  });

  appTest('no routes: the empty state', (tester) async {
    await openHome(tester, Now(tk(friday, 7, 0)));
    expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
    expect(find.text('Yoʻnalish qoʻshish'), findsOneWidget);
  });
}
