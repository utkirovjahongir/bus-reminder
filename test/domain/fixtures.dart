import 'package:vaqtida/domain/model/bus_route.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/time/local_date.dart';
import 'package:vaqtida/domain/time/tashkent.dart';

/// Friday 9 October 2026, the day in the designs.
final friday = LocalDate(2026, 10, 9);

/// The Tashkent instant on [date] at [hour]:[minute]:[second].
DateTime tk(LocalDate date, int hour, int minute, [int second = 0]) =>
    Tashkent.at(date, hour * 60 + minute).add(Duration(seconds: second));

/// "08:20" in Tashkent time.
String hm(DateTime instant) {
  final minutes = Tashkent.minuteOfDay(instant);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(minutes ~/ 60)}:${two(minutes % 60)}';
}

/// "2026-10-09 08:20" in Tashkent time.
String dhm(DateTime instant) => '${Tashkent.dateOf(instant)} ${hm(instant)}';

/// The design's route: bus 51 at Novza, 08:20, walk 7, buffer 2, lead 10.
BusRoute route({
  int id = 1,
  String name = 'Uy → Ish',
  int busTime = 8 * 60 + 20,
  int walkMin = 7,
  int bufferMin = 2,
  int leadMin = 10,
  int? intervalMin,
  Recurrence recurrence = const Daily(),
  bool paused = false,
  DateTime? archivedAt,
  String stopName = 'Novza',
  String busNumber = '51',
  String? stopId,
  String? stopTowards,
  String? patternId,
}) => BusRoute(
  id: id,
  name: name,
  stopId: stopId,
  stopName: stopName,
  stopTowards: stopTowards,
  busNumber: busNumber,
  patternId: patternId,
  busTime: busTime,
  walkMin: walkMin,
  bufferMin: bufferMin,
  leadMin: leadMin,
  intervalMin: intervalMin,
  recurrence: recurrence,
  paused: paused,
  archivedAt: archivedAt,
);
