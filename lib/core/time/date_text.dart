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
