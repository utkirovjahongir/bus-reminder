import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_services.dart';

Future<TestServices> pumpApp(
  WidgetTester tester, {
  required String phoneLanguage,
}) async {
  final t = await TestServices.create(phoneLanguage: phoneLanguage);
  addTearDown(t.close);
  await tester.pumpWidget(t.app());
  await tester.pumpAndSettle();
  return t;
}

void main() {
  testWidgets('onboarding leads to the tabs, and the wizard opens over them', (
    tester,
  ) async {
    final t = await pumpApp(tester, phoneLanguage: 'uz');

    expect(find.text('Bekatda\nkutmang.'), findsOneWidget);
    await tester.ensureVisible(find.text('Roʻyxatdan oʻtmasdan boshlash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Roʻyxatdan oʻtmasdan boshlash'));
    await tester.pumpAndSettle();

    expect(find.text('Eslatma oʻz vaqtida kelishi uchun'), findsOneWidget);
    await tester.ensureVisible(find.text('Boshlash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Boshlash'));
    await tester.pumpAndSettle();

    expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
    expect(find.text('Asosiy'), findsOneWidget);
    // Survives a restart: it is in the database, not only in memory.
    final stored = await t.services.settings.load(deviceLanguageCode: 'uz');
    expect(stored.onboardingDone, isTrue);

    await tester.tap(find.text('Sozlamalar'));
    await tester.pumpAndSettle();
    expect(find.text('Sozlamalar'), findsNWidgets(2)); // title and tab

    await tester.tap(find.text('Asosiy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yoʻnalish qoʻshish'));
    await tester.pumpAndSettle();
    expect(find.text('Yangi yoʻnalish · 1 / 3'), findsOneWidget);
    expect(find.text('Asosiy'), findsNothing); // the wizard covers the tabs

    final back = MaterialLocalizations.of(
      tester.element(find.text('Yangi yoʻnalish · 1 / 3')),
    );
    await tester.tap(find.bySemanticsLabel(back.backButtonTooltip));
    await tester.pumpAndSettle();
    expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
  });

  testWidgets('a Russian phone starts in Russian', (tester) async {
    await pumpApp(tester, phoneLanguage: 'ru');
    expect(find.text('Не ждите\nна остановке.'), findsOneWidget);
    expect(find.text('Продолжить'), findsOneWidget);
    expect(find.text('Начать без регистрации'), findsOneWidget);
  });

  testWidgets('the theme is ours, not Material defaults', (tester) async {
    await pumpApp(tester, phoneLanguage: 'uz');
    final theme = Theme.of(tester.element(find.text('Davom etish')));
    expect(theme.scaffoldBackgroundColor, const Color(0xFF111311));
    expect(theme.colorScheme.primary, const Color(0xFFFFD23F));
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Golos Text');
  });
}
