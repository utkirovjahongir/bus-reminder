import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/app.dart';
import 'package:vaqtida/core/di/providers.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  required String phoneLanguage,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [deviceLanguageCodeProvider.overrideWithValue(phoneLanguage)],
      child: const VaqtidaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('onboarding leads to the tabs, and the wizard opens over them', (
    tester,
  ) async {
    await pumpApp(tester, phoneLanguage: 'uz');

    expect(find.text('Bekatda\nkutmang.'), findsOneWidget);
    await tester.tap(find.text('Boshlash'));
    await tester.pumpAndSettle();

    expect(find.text('Eslatma oʻz vaqtida kelishi uchun'), findsOneWidget);
    await tester.tap(find.text('Boshlash'));
    await tester.pumpAndSettle();

    expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
    expect(find.text('Asosiy'), findsOneWidget);

    await tester.tap(find.text('Sozlamalar'));
    await tester.pumpAndSettle();
    expect(find.text('Sozlamalar'), findsNWidgets(2)); // title and tab

    await tester.tap(find.text('Asosiy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yoʻnalish qoʻshish'));
    await tester.pumpAndSettle();
    expect(find.text('Yangi yoʻnalish'), findsOneWidget);
    expect(find.text('Asosiy'), findsNothing); // the wizard covers the tabs

    final back = MaterialLocalizations.of(
      tester.element(find.text('Yangi yoʻnalish')),
    );
    await tester.tap(find.bySemanticsLabel(back.backButtonTooltip));
    await tester.pumpAndSettle();
    expect(find.text('Hali yoʻnalish yoʻq'), findsOneWidget);
  });

  testWidgets('a Russian phone starts in Russian', (tester) async {
    await pumpApp(tester, phoneLanguage: 'ru');
    expect(find.text('Не ждите\nна остановке.'), findsOneWidget);
    expect(find.text('Начать'), findsOneWidget);
  });

  testWidgets('the theme is ours, not Material defaults', (tester) async {
    await pumpApp(tester, phoneLanguage: 'uz');
    final theme = Theme.of(tester.element(find.text('Boshlash')));
    expect(theme.scaffoldBackgroundColor, const Color(0xFF111311));
    expect(theme.colorScheme.primary, const Color(0xFFFFD23F));
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Golos Text');
  });
}
