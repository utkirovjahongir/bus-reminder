import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/l10n/app_language.dart';

import '../support/test_services.dart';

Future<TestServices> start(
  WidgetTester tester, {
  bool exact = true,
  bool notifications = true,
  String maker = 'Google',
}) async {
  final t = await TestServices.create(exactAllowed: exact);
  addTearDown(t.close);
  t.gateway.notificationsAllowed = notifications;
  t.system.maker = maker;
  tester.view.physicalSize = const Size(390 * 3, 900 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(t.app());
  await tester.pumpAndSettle();
  return t;
}

Future<void> tapText(WidgetTester tester, String text) async {
  // The first match: "Ruxsat berish" shows once per missing permission.
  final target = find.text(text).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  group('Kirish', () {
    appTest('+998 is fixed; the rest formats; Davom etish saves it', (
      tester,
    ) async {
      final t = await start(tester);
      expect(find.text('+998'), findsOneWidget);

      Finder continueButton() => find.ancestor(
        of: find.text('Davom etish'),
        matching: find.byType(InkWell),
      );
      expect(tester.widget<InkWell>(continueButton()).onTap, isNull);

      await tester.enterText(find.byType(TextField), '9012345');
      await tester.pump();
      expect(fieldText(tester), '90 123 45');
      expect(tester.widget<InkWell>(continueButton()).onTap, isNull);

      // A pasted full number loses its 998.
      await tester.enterText(find.byType(TextField), '+998 90 123 45 67');
      await tester.pump();
      expect(fieldText(tester), '90 123 45 67');
      expect(tester.widget<InkWell>(continueButton()).onTap, isNotNull);

      await tapText(tester, 'Davom etish');
      expect(find.text('Eslatma oʻz vaqtida kelishi uchun'), findsOneWidget);
      expect((await t.storedSettings()).phone, '901234567');
    });

    appTest('starting without signing up keeps no number', (tester) async {
      final t = await start(tester);
      await tapText(tester, 'Roʻyxatdan oʻtmasdan boshlash');
      expect(find.text('Eslatma oʻz vaqtida kelishi uchun'), findsOneWidget);
      expect((await t.storedSettings()).phone, isNull);
    });

    appTest('the language switch changes the app and is saved', (tester) async {
      final t = await start(tester);
      await tapText(tester, 'Русский');
      expect(find.text('Не ждите\nна остановке.'), findsOneWidget);
      expect((await t.storedSettings()).language, AppLanguage.ru);
      expect(t.gateway.languageTitle, 'Напоминание о выходе');
      await tapText(tester, 'Oʻzbekcha');
      expect(find.text('Bekatda\nkutmang.'), findsOneWidget);
    });
  });

  group('Ruxsatlar', () {
    appTest('all granted: pills, no Keyinroq, Boshlash goes home', (
      tester,
    ) async {
      final t = await start(tester);
      await tapText(tester, 'Roʻyxatdan oʻtmasdan boshlash');
      expect(find.text('Berildi'), findsNWidgets(2));
      expect(find.text('Keyinroq'), findsNothing);
      await tapText(tester, 'Boshlash');
      expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
      expect((await t.storedSettings()).onboardingDone, isTrue);
    });

    appTest('missing ones get a button; Keyinroq still lets you in', (
      tester,
    ) async {
      final t = await start(tester, exact: false, notifications: false);
      await tapText(tester, 'Roʻyxatdan oʻtmasdan boshlash');
      expect(find.text('Berildi'), findsNothing);
      expect(find.text('Ruxsat berish'), findsNWidgets(2));

      await tapText(tester, 'Ruxsat berish'); // notifications: Android asks
      expect(find.text('Berildi'), findsOneWidget);
      expect(t.gateway.notificationsAllowed, isTrue);

      await tapText(tester, 'Keyinroq');
      expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
    });

    appTest('notifications refused: the next tap opens settings, not Android', (
      tester,
    ) async {
      final t = await start(tester, notifications: false);
      t.gateway.grantOnRequest = false;
      await tapText(tester, 'Roʻyxatdan oʻtmasdan boshlash');

      await tapText(tester, 'Ruxsat berish');
      expect(t.gateway.notificationRequests, 1);
      expect(find.textContaining('Android ruxsat oynasini'), findsOneWidget);

      await tapText(tester, 'Sozlamalarda yoqish');
      expect(t.system.notificationSettingsOpened, 1);
      expect(t.gateway.notificationRequests, 1); // not asked a dead second time
    });

    appTest('a Xiaomi with battery limits gets the guide and a test', (
      tester,
    ) async {
      final t = await start(tester, maker: 'Xiaomi');
      await tapText(tester, 'Roʻyxatdan oʻtmasdan boshlash');
      await tapText(tester, 'Boshlash');

      expect(find.text('Telefon eslatmani toʻxtatmasin'), findsOneWidget);
      expect(find.textContaining('Xiaomi telefonlari'), findsOneWidget);
      expect(
        find.text('“Avtomatik ishga tushirish”ni yoqing.'),
        findsOneWidget,
      );

      await tapText(tester, 'Sozlamalarni ochish');
      expect(t.system.settingsOpened, 1);

      await tapText(tester, 'Sinab koʻrish');
      expect(t.gateway.scheduled, hasLength(2)); // a test trip
      expect(find.textContaining('Sinov eslatmasi'), findsOneWidget);

      await tapText(tester, 'Tayyor');
      expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
      expect((await t.storedSettings()).onboardingDone, isTrue);
    });
  });
}

String fieldText(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;
