import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:vaqtida/core/l10n/app_language.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/planner/notification_ids.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

Future<TestServices> openSettings(WidgetTester tester) async {
  PackageInfo.setMockInitialValues(
    appName: 'Vaqtida',
    packageName: 'uz.twivdev.vaqtida',
    version: '0.1.0',
    buildNumber: '1',
    buildSignature: '',
  );
  final t = await TestServices.create(clock: Clock.fixed(tk(friday, 7, 0)));
  await t.skipOnboarding();
  await t.services.routes.save(route(id: 0), now: tk(friday, 7, 0));
  await t.services.scheduler.reconcile('test');
  tester.view.physicalSize = const Size(390 * 3, 1000 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(t.app());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sozlamalar'));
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

void main() {
  appTest('language: the app, the reminders and the channels follow', (
    tester,
  ) async {
    final t = await openSettings(tester);
    await tapText(tester, 'Русский');
    expect(find.text('Настройки'), findsWidgets);
    expect((await t.storedSettings()).language, AppLanguage.ru);
    expect(t.gateway.languageTitle, 'Напоминание о выходе');
    final (remind, _) = t.gateway.scheduled.values.first;
    expect(remind.title, startsWith('Выходите'));
  });

  appTest('sound off moves reminders to the silent channels', (tester) async {
    final t = await openSettings(tester);
    await tester.tap(find.bySemanticsLabel('Ovoz va tebranish'));
    await tester.pumpAndSettle();
    expect((await t.storedSettings()).sound, isFalse);
    expect(t.gateway.scheduled.values.map((e) => e.$1.channel).toSet(), {
      ReminderChannel.remindSilent,
      ReminderChannel.leaveNowSilent,
    });
  });

  appTest('a new sound moves every reminder to its channels', (tester) async {
    final t = await openSettings(tester);
    expect(find.text('Telefon ovozi'), findsOneWidget); // the default
    await tapText(tester, 'Eslatma ovozi');

    // A tap on a row picks it and plays it; ▶ only plays.
    await tapText(tester, 'Arfa');
    expect(t.system.played, ['reminder_harp']);
    await tester.tap(find.bySemanticsLabel('Tinglash: Telefon ovozi'));
    await tester.pumpAndSettle();
    expect(t.system.played.last, isNull); // the phone's own sound
    await tapText(tester, 'Tayyor');

    expect((await t.storedSettings()).reminderSound, ReminderSound.harp);
    expect(t.gateway.scheduled.values.map((e) => e.$1.channel.id).toSet(), {
      'remind_harp',
      'leave_now_harp',
    });
    expect(t.gateway.keptSound, ReminderSound.harp); // the others dropped
    expect(find.text('Arfa'), findsOneWidget); // the row shows the choice

    // Sound off: silent channels, and no sound to pick.
    await tester.tap(find.bySemanticsLabel('Ovoz va tebranish'));
    await tester.pumpAndSettle();
    expect(find.text('Eslatma ovozi'), findsNothing);
    expect(t.gateway.scheduled.values.map((e) => e.$1.channel).toSet(), {
      ReminderChannel.remindSilent,
      ReminderChannel.leaveNowSilent,
    });
  });

  appTest('second reminder off drops every "Hozir chiqing"', (tester) async {
    final t = await openSettings(tester);
    await tester.tap(find.bySemanticsLabel('Ikkinchi eslatma'));
    await tester.pumpAndSettle();
    expect((await t.storedSettings()).secondReminder, isFalse);
    expect(t.gateway.scheduled.values.map((e) => e.$1.title).toSet(), {
      '10 daqiqadan keyin chiqing',
    });
  });

  appTest('defaults for new routes are edited in a sheet', (tester) async {
    final t = await openSettings(tester);
    expect(find.text('2 daq'), findsOneWidget);
    await tapText(tester, 'Bekatda zaxira');
    await tester.tap(find.bySemanticsLabel('Koʻpaytirish'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Tayyor');
    expect(find.text('3 daq'), findsOneWidget);
    expect((await t.storedSettings()).defaultBufferMin, 3);
  });

  appTest('archive: a finished trip comes back for a new date', (tester) async {
    final t = await openSettings(tester);
    final id = await t.services.routes.save(
      route(id: 0, name: 'Shifoxonaga', recurrence: Once(friday)),
      now: tk(friday, 7, 0),
    );
    await t.services.routes.archive([id], now: tk(friday, 9, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 ta'), findsOneWidget);

    await tapText(tester, 'Bir martalik yoʻnalishlar arxivi');
    expect(find.text('Shifoxonaga'), findsOneWidget);
    await tapText(tester, 'Qayta yoqish');
    await tapText(tester, '12-oktabr');

    final back = (await t.services.routes.byId(id))!;
    expect(back.archivedAt, isNull);
    expect(back.recurrence, Once(friday.addDays(3)));
    expect(
      t.gateway.scheduled.keys,
      contains(
        NotificationIds.of(id, friday.addDays(3), NotificationKind.remind),
      ),
    );
    expect(find.text('Shifoxonaga'), findsNothing);
  });

  appTest('about: credits, version and the way to Diagnostika', (tester) async {
    await openSettings(tester);
    await tapText(tester, 'Ilova haqida');
    expect(find.textContaining('© OpenStreetMap'), findsOneWidget);
    expect(find.text('Versiya 0.1.0+1'), findsOneWidget);
    await tapText(tester, 'Diagnostika');
    expect(find.text('Bildirishnoma sinovi'), findsOneWidget);
  });

  appTest('permissions open from Settings and close back to it', (
    tester,
  ) async {
    await openSettings(tester);
    await tapText(tester, 'Ruxsatlar va batareya');
    expect(find.text('Eslatma oʻz vaqtida kelishi uchun'), findsOneWidget);
    await tapText(tester, 'Boshlash');
    expect(find.text('Ruxsatlar va batareya'), findsOneWidget);
  });
}
