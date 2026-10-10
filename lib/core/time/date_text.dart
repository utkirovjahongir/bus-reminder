import '../../domain/time/tashkent.dart';
import '../l10n/app_language.dart';

const _uzWeekdays = [
  'Dushanba',
  'Seshanba',
  'Chorshanba',
  'Payshanba',
  'Juma',
  'Shanba',
  'Yakshanba',
];
const _uzMonths = [
  'yanvar',
  'fevral',
  'mart',
  'aprel',
  'may',
  'iyun',
  'iyul',
  'avgust',
  'sentabr',
  'oktabr',
  'noyabr',
  'dekabr',
];
const _ruWeekdays = [
  'Понедельник',
  'Вторник',
  'Среда',
  'Четверг',
  'Пятница',
  'Суббота',
  'Воскресенье',
];
const _ruMonths = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

/// "Juma, 9-oktabr" / "Пятница, 9 октября" (docs/SPEC.md §9).
///
/// Reads [date]'s year, month and day as they are: the caller passes a
/// Tashkent date. Plain Dart, so the notification isolate can use it too.
String weekdayAndDate(
  DateTime date,
  AppLanguage language,
) => switch (language) {
  AppLanguage.uz =>
    '${_uzWeekdays[date.weekday - 1]}, ${date.day}-${_uzMonths[date.month - 1]}',
  AppLanguage.ru =>
    '${_ruWeekdays[date.weekday - 1]}, ${date.day} ${_ruMonths[date.month - 1]}',
};

/// "08:20": the Tashkent clock time of [instant], 24-hour (docs/SPEC.md §1).
String clockTime(DateTime instant) {
  final minutes = Tashkent.minuteOfDay(instant);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(minutes ~/ 60)}:${two(minutes % 60)}';
}

const _uzShort = ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'];
const _ruShort = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

/// Day chips (design 07): "Du" … "Ya" / "Пн" … "Вс"; ISO weekday 1–7.
String weekdayShort(int weekday, AppLanguage language) => switch (language) {
  AppLanguage.uz => _uzShort[weekday - 1],
  AppLanguage.ru => _ruShort[weekday - 1],
};

/// "14-oktabr" / "14 октября".
String dayMonth(DateTime date, AppLanguage language) => switch (language) {
  AppLanguage.uz => '${date.day}-${_uzMonths[date.month - 1]}',
  AppLanguage.ru => '${date.day} ${_ruMonths[date.month - 1]}',
};

const _ruDative = [
  'понедельникам',
  'вторникам',
  'средам',
  'четвергам',
  'пятницам',
  'субботам',
  'воскресеньям',
];

/// The days in a summary sentence, Monday first: "dushanba, chorshanba,
/// juma" / "понедельникам, средам и пятницам" (after "Har" / "По").
String weekdayList(Iterable<int> days, AppLanguage language) {
  final sorted = days.toList()..sort();
  switch (language) {
    case AppLanguage.uz:
      return sorted.map((d) => _uzWeekdays[d - 1].toLowerCase()).join(', ');
    case AppLanguage.ru:
      final words = sorted.map((d) => _ruDative[d - 1]).toList();
      return words.length < 2
          ? words.join()
          : '${words.sublist(0, words.length - 1).join(', ')} и ${words.last}';
  }
}

/// "08:11" for minutes after midnight, wrapping past either end of the day
/// (a reminder for a 00:05 bus is "23:46").
String clockFromMinutes(int minutes) {
  final m = ((minutes % 1440) + 1440) % 1440;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(m ~/ 60)}:${two(m % 60)}';
}

const _ruOnDay = [
  'в понедельник',
  'во вторник',
  'в среду',
  'в четверг',
  'в пятницу',
  'в субботу',
  'в воскресенье',
];

/// "dushanba kuni" / "в понедельник": when a trip is later in the week.
String weekdayOn(int weekday, AppLanguage language) => switch (language) {
  AppLanguage.uz => '${_uzWeekdays[weekday - 1].toLowerCase()} kuni',
  AppLanguage.ru => _ruOnDay[weekday - 1],
};
