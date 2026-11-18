import 'package:drift/drift.dart';

import '../domain/model/bus_route.dart';
import '../domain/model/occurrence.dart';
import '../domain/model/recurrence.dart';
import '../domain/model/tap.dart';
import '../domain/time/local_date.dart';
import 'db/app_database.dart';

/// Recurrence in one text column: `daily`, `weekdays`, `custom:1,3,5`
/// (sorted) or `once:2026-10-14`. Changing this format needs a migration.
abstract final class RecurrenceCodec {
  static String encode(Recurrence r) => switch (r) {
    Daily() => 'daily',
    Weekdays() => 'weekdays',
    Custom(:final days) => 'custom:${(days.toList()..sort()).join(',')}',
    Once(:final date) => 'once:${date.toIso()}',
  };

  static Recurrence decode(String text) {
    final colon = text.indexOf(':');
    final kind = colon < 0 ? text : text.substring(0, colon);
    final value = colon < 0 ? null : text.substring(colon + 1);
    return switch ((kind, value)) {
      ('daily', null) => const Daily(),
      ('weekdays', null) => const Weekdays(),
      ('custom', '') => Custom(const <int>[]),
      ('custom', final days?) => Custom(days.split(',').map(int.parse)),
      ('once', final date?) => Once(LocalDate.parse(date)),
      _ => throw FormatException('Unknown recurrence', text),
    };
  }
}

extension RouteRowMapping on RouteRow {
  BusRoute toDomain() => BusRoute(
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
    recurrence: RecurrenceCodec.decode(recurrence),
    paused: paused,
    archivedAt: archivedAt?.toUtc(),
  );
}

/// The columns of [route] for an insert or update; [route.id] is not one
/// of them.
RoutesCompanion routeCompanion(BusRoute route, {required DateTime now}) =>
    RoutesCompanion(
      name: Value(route.name.trim()),
      stopId: Value(route.stopId),
      stopName: Value(route.stopName.trim()),
      stopTowards: Value(route.stopTowards),
      busNumber: Value(route.busNumber.trim()),
      patternId: Value(route.patternId),
      busTime: Value(route.busTime),
      walkMin: Value(route.walkMin),
      bufferMin: Value(route.bufferMin),
      leadMin: Value(route.leadMin),
      intervalMin: Value(route.intervalMin),
      recurrence: Value(RecurrenceCodec.encode(route.recurrence)),
      paused: Value(route.paused),
      archivedAt: Value(route.archivedAt?.toUtc()),
      updatedAt: Value(now.toUtc()),
    );

extension OverrideRowMapping on OverrideRow {
  OccurrenceOverride toDomain() => OccurrenceOverride(
    routeId: routeId,
    serviceDate: LocalDate.parse(serviceDate),
    leftAt: leftAt?.toUtc(),
    busShiftMin: busShiftMin,
    skipped: skipped,
  );
}

OverrideRow overrideRow(OccurrenceOverride o) => OverrideRow(
  routeId: o.routeId,
  serviceDate: o.serviceDate.toIso(),
  leftAt: o.leftAt?.toUtc(),
  busShiftMin: o.busShiftMin,
  skipped: o.skipped,
);

extension TapRowMapping on TapRow {
  Tap toDomain() => Tap(
    id: id,
    kind: kind,
    at: at.toUtc(),
    routeId: routeId,
    serviceDate: serviceDate == null ? null : LocalDate.parse(serviceDate!),
    stopId: stopId,
    patternId: patternId,
    stopName: stopName,
    busNumber: busNumber,
    scheduledBusAt: scheduledBusAt?.toUtc(),
    source: source,
  );
}

TapsCompanion tapCompanion(Tap tap) => TapsCompanion.insert(
  kind: tap.kind,
  at: tap.at.toUtc(),
  routeId: Value(tap.routeId),
  serviceDate: Value(tap.serviceDate?.toIso()),
  stopId: Value(tap.stopId),
  patternId: Value(tap.patternId),
  stopName: tap.stopName,
  busNumber: tap.busNumber,
  scheduledBusAt: Value(tap.scheduledBusAt?.toUtc()),
  source: tap.source,
);
