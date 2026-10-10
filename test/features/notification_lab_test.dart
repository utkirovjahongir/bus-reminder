import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/di/providers.dart';
import 'package:vaqtida/core/system/system_info.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';

import '../notifications/fakes.dart';
import '../support/test_services.dart';

class FakeSystemInfo implements SystemInfo {
  @override
  Future<String> summary() async => 'Xiaomi Redmi 13 · Android 14 (API 34)';

  @override
  Future<bool> batteryUnrestricted() async => false;

  @override
  Future<bool> openAppSettingsPage() async => true;

  @override
  Future<String> manufacturer() async => 'Xiaomi';
}

Future<FakeGateway> openLab(WidgetTester tester, {bool exact = true}) async {
  final t = await TestServices.create(exactAllowed: exact);
  addTearDown(t.close);
  tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    t.app(overrides: [systemInfoProvider.overrideWithValue(FakeSystemInfo())]),
  );
  await tester.pumpAndSettle();
  for (var i = 0; i < 2; i++) {
    await tester.tap(find.text('Boshlash'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Sozlamalar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Bildirishnoma sinovi'));
  await tester.pumpAndSettle();
  return t.gateway;
}

void main() {
  testWidgets('shows the phone and its permissions', (tester) async {
    await openLab(tester);
    expect(find.text('Xiaomi Redmi 13 · Android 14 (API 34)'), findsOneWidget);
    expect(find.text('Bor'), findsNWidgets(2)); // notifications, exact alarms
    expect(find.text('Cheklangan'), findsOneWidget); // battery
    expect(find.text('Hozircha yoʻq'), findsNWidgets(2)); // pending, log
  });

  testWidgets('schedules a test trip in the chosen mode', (tester) async {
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

  testWidgets('warns when Android only takes it inexactly', (tester) async {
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
