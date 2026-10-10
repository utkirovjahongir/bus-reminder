import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/l10n/app_language.dart';
import 'package:vaqtida/core/time/date_text.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/time/local_date.dart';
import 'package:vaqtida/features/route_wizard/route_draft.dart';
import 'package:vaqtida/features/route_wizard/wizard_summary.dart';
import 'package:vaqtida/notifications/notification_responder.dart';

import '../domain/fixtures.dart';

void main() {
  final uz = l10nForCode('uz');
  final ru = l10nForCode('ru');
  final morning = tk(friday, 7, 0);

  RouteDraft ready({
    TripRepeat mode = TripRepeat.daily,
    Set<int> days = const {1, 3, 5},
    LocalDate? once,
  }) => RouteDraft.fresh(bufferMin: 2, leadMin: 10, today: friday).copyWith(
    stopName: 'Novza',
    busNumber: '51',
    busTime: 8 * 60 + 20,
    mode: mode,
    customDays: days,
    onceDate: once,
  );

  group('draft', () {
    test('a new draft takes the defaults and has no bus time yet', () {
      final d = RouteDraft.fresh(bufferMin: 3, leadMin: 15, today: friday);
      expect((d.bufferMin, d.leadMin, d.walkMin), (3, 15, 7));
      expect(d.mode, TripRepeat.weekdays);
      expect(d.busTime, isNull);
      expect(d.stopStepDone, isFalse);
      expect(d.canSave(morning), isFalse);
    });

    test('an empty name becomes "stop · bus"', () {
      expect(ready().effectiveName, 'Novza · 51');
      expect(ready().copyWith(name: '  Uy → Ish ').effectiveName, 'Uy → Ish');
    });

    test('stop step needs a stop and a bus, and a name that fits', () {
      expect(ready().stopStepDone, isTrue);
      expect(ready().copyWith(busNumber: ' ').stopStepDone, isFalse);
      expect(ready().copyWith(name: 'x' * 31).stopStepDone, isFalse);
    });

    test('tapping a day in weekdays switches to custom', () {
      final d = ready(mode: TripRepeat.weekdays).toggleDay(6);
      expect(d.mode, TripRepeat.custom);
      expect(d.recurrence, Custom({1, 2, 3, 4, 5, 6}));
    });

    test('switching modes keeps the once date and the custom days', () {
      final wed = LocalDate(2026, 10, 14);
      final d = ready(mode: TripRepeat.once, once: wed)
          .copyWith(mode: TripRepeat.custom, customDays: {2})
          .copyWith(mode: TripRepeat.once);
      expect(d.recurrence, Once(wed));
      expect(d.copyWith(mode: TripRepeat.custom).recurrence, Custom({2}));
    });

    test('a saved route comes back as the same draft', () {
      for (final r in [
        const Daily(),
        const Weekdays(),
        Custom({2, 4}),
        Once(LocalDate(2026, 10, 14)),
      ]) {
        final original = route(recurrence: r, intervalMin: 20, walkMin: 9);
        final back = RouteDraft.fromRoute(original, today: friday).toRoute();
        expect(back.recurrence, r);
        expect(back.busTime, original.busTime);
        expect((back.walkMin, back.intervalMin), (9, 20));
      }
    });

    test('cannot save an empty custom set or a once trip that has gone', () {
      expect(
        ready(mode: TripRepeat.custom, days: {}).canSave(morning),
        isFalse,
      );
      expect(
        ready(mode: TripRepeat.once, once: friday).canSave(tk(friday, 9, 0)),
        isFalse,
      );
      expect(
        ready(mode: TripRepeat.once, once: friday).canSave(morning),
        isTrue,
      );
    });
  });

  group('summary (design 07)', () {
    String s(
      RouteDraft d, {
      DateTime? now,
      AppLanguage lang = AppLanguage.uz,
    }) => wizardSummary(
      d,
      lang == AppLanguage.uz ? uz : ru,
      lang,
      now ?? morning,
    );

    test('every mode, in Uzbek', () {
      expect(
        s(ready()),
        'Har kuni soat 08:01 da eslatamiz, 08:11 da chiqasiz.',
      );
      expect(
        s(ready(mode: TripRepeat.weekdays)),
        'Har ish kuni soat 08:01 da eslatamiz, 08:11 da chiqasiz.',
      );
      expect(
        s(ready(mode: TripRepeat.custom)),
        'Har dushanba, chorshanba, juma soat 08:01 da eslatamiz, '
        '08:11 da chiqasiz.',
      );
      expect(
        s(ready(mode: TripRepeat.once, once: LocalDate(2026, 10, 14))),
        '14-oktabr kuni soat 08:01 da eslatamiz, 08:11 da chiqasiz.',
      );
    });

    test('in Russian, with the days declined', () {
      expect(
        s(ready(mode: TripRepeat.custom), lang: AppLanguage.ru),
        'По понедельникам, средам и пятницам напомним в 08:01, '
        'выходите в 08:11.',
      );
    });

    test('what today looks like when saved late (SPEC §3)', () {
      expect(
        s(ready(), now: tk(friday, 8, 5)),
        endsWith(
          'Bugun eslatma vaqti oʻtgan: faqat 08:11 da “Hozir chiqing” keladi.',
        ),
      );
      expect(
        s(ready(), now: tk(friday, 8, 15)),
        endsWith('Bugungi vaqt oʻtdi: eslatmalar keyingi safardan boshlanadi.'),
      );
      // Friday is not a Monday/Wednesday trip: nothing about today.
      expect(
        s(
          ready(mode: TripRepeat.custom, days: {1, 3}),
          now: tk(friday, 8, 5),
        ),
        isNot(contains('Bugun')),
      );
    });

    test('until it can be planned', () {
      expect(s(ready().copyWith(busTime: null)), 'Avtobus vaqtini tanlang.');
      expect(
        s(ready(mode: TripRepeat.custom, days: {})),
        'Kamida bitta kunni tanlang.',
      );
      expect(
        s(
          ready(mode: TripRepeat.once, once: friday),
          now: tk(friday, 9, 0),
        ),
        startsWith('Bu vaqt oʻtib ketgan'),
      );
    });
  });

  group('date helpers', () {
    test('clock wraps around midnight', () {
      expect(clockFromMinutes(8 * 60 + 11), '08:11');
      expect(clockFromMinutes(-14), '23:46');
      expect(clockFromMinutes(24 * 60 + 5), '00:05');
    });

    test('day chips and dates', () {
      expect(weekdayShort(1, AppLanguage.uz), 'Du');
      expect(weekdayShort(7, AppLanguage.ru), 'Вс');
      expect(dayMonth(DateTime(2026, 10, 14), AppLanguage.uz), '14-oktabr');
      expect(dayMonth(DateTime(2026, 10, 14), AppLanguage.ru), '14 октября');
      expect(weekdayList({5}, AppLanguage.ru), 'пятницам');
      expect(weekdayList({6, 7}, AppLanguage.uz), 'shanba, yakshanba');
    });
  });
}
