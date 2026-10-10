import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/l10n/app_language.dart';
import 'package:vaqtida/core/time/date_text.dart';

void main() {
  test('Uzbek: weekday, then day-month with a hyphen (design 03)', () {
    expect(
      weekdayAndDate(DateTime(2026, 10, 9), AppLanguage.uz),
      'Juma, 9-oktabr',
    );
    expect(
      weekdayAndDate(DateTime(2026, 1, 5), AppLanguage.uz),
      'Dushanba, 5-yanvar',
    );
    expect(
      weekdayAndDate(DateTime(2026, 9, 13), AppLanguage.uz),
      'Yakshanba, 13-sentabr',
    );
  });

  test('Russian: weekday, then day and the month in the genitive', () {
    expect(
      weekdayAndDate(DateTime(2026, 10, 9), AppLanguage.ru),
      'Пятница, 9 октября',
    );
    expect(
      weekdayAndDate(DateTime(2026, 3, 1), AppLanguage.ru),
      'Воскресенье, 1 марта',
    );
  });

  test('first-run language follows the phone only for Russian', () {
    expect(AppLanguage.fromDeviceLanguageCode('ru'), AppLanguage.ru);
    expect(AppLanguage.fromDeviceLanguageCode('uz'), AppLanguage.uz);
    expect(AppLanguage.fromDeviceLanguageCode('en'), AppLanguage.uz);
  });
}
