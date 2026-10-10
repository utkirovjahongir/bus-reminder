import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/features/diagnostics/notification_lab_controller.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';

import '../notifications/fakes.dart';
import '../support/test_services.dart';

Future<FakeGateway> openLab(WidgetTester tester, {bool exact = true}) async {
  final t = await TestServices.create(exactAllowed: exact);
  addTearDown(t.close);
  t.system.maker = 'Xiaomi';
  await t.skipOnboarding();
  tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(t.app());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sozlamalar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ilova haqida'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Diagnostika'));
  await tester.pumpAndSettle();
  return t.gateway;
}

void main() {
  appTest('the shared report carries the last reconcile and the taps', (
    tester,
  ) async {
    await openLab(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.text('Bildirishnoma sinovi')),
    );
    final report = await container
        .read(notificationLabProvider.notifier)
        .fullReport();
    expect(report, contains('Xiaomi Phone'));
    expect(report, contains('reconcile: '));
    expect(report, contains('id,kind,at,route_id'));
    expect(report, contains('Xarita ochilgan: 0 marta'));
  });

  appTest('shows the phone and its permissions', (tester) async {
    await openLab(tester);
    expect(find.text('Xiaomi Phone · Android 14 (API 34)'), findsOneWidget);
    expect(find.text('Bor'), findsNWidgets(2)); // notifications, exact alarms
    expect(find.text('Cheklangan'), findsOneWidget); // battery
    expect(find.text('Xarita ochilgan: 0 marta'), findsOneWidget);
    expect(find.text('Hozircha yoʻq'), findsNWidgets(2)); // pending, log
  });

  appTest('schedules a test trip in the chosen mode', (tester) async {
    final gateway = await openLab(tester);
    await tester.tap(find.text('alarmClock'));
    await tester.tap(find.text('Eslatma qoʻyish'));
    await tester.pumpAndSettle();

    expect(gateway.scheduled, hasLength(2));
    expect(gateway.scheduled.values.map((e) => e.$2).toSet(), {
      ScheduleMode.alarmClock,
    });
    expect(find.textContaining('(alarmClock)'), findsWidgets);
    // The pending list shows the first reminder as "#id  title".
    expect(
      find.textContaining(RegExp(r'^#\d+  2 daqiqadan keyin chiqing$')),
      findsOneWidget,
    );
  });

  appTest('warns when Android only takes it inexactly', (tester) async {
    await openLab(tester, exact: false);
    expect(find.text('Yoʻq'), findsOneWidget);
    await tester.tap(find.text('Eslatma qoʻyish'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Aniq signalga ruxsat yoʻq: oddiy rejimda qoʻyildi, kechikishi mumkin.',
      ),
      findsOneWidget,
    );
  });
}
