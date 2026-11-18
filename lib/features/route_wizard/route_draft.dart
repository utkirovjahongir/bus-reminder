import 'package:flutter/foundation.dart';

import '../../domain/model/bus_route.dart';
import '../../domain/model/recurrence.dart';
import '../../domain/model/route_pattern.dart';
import '../../domain/model/route_validation.dart';
import '../../domain/time/local_date.dart';

/// The four mode pills of design 07.
enum TripRepeat { once, daily, weekdays, custom }

const _keep = Object();

/// What the wizard holds across its three steps (designs 05–07). A new
/// route starts from the settings' defaults; editing starts from the route.
@immutable
class RouteDraft {
  const RouteDraft({
    this.id = 0,
    this.step = 0,
    this.name = '',
    this.stopId,
    this.stopName = '',
    this.stopTowards,
    this.stopBuses = const [],
    this.freeText = false,
    this.busNumber = '',
    this.patternId,
    this.patternChoices = const [],
    this.walkMin = defaultWalkMin,
    required this.bufferMin,
    required this.leadMin,
    this.intervalMin,
    this.busTime,
    this.mode = TripRepeat.weekdays,
    required this.onceDate,
    this.customDays = const {1, 2, 3, 4, 5},
    this.paused = false,
  });

  /// The walk the design starts from.
  static const defaultWalkMin = 7;

  factory RouteDraft.fresh({
    required int bufferMin,
    required int leadMin,
    required LocalDate today,
  }) => RouteDraft(bufferMin: bufferMin, leadMin: leadMin, onceDate: today);

  factory RouteDraft.fromRoute(
    BusRoute r, {
    List<String> stopBuses = const [],
    required LocalDate today,
  }) => RouteDraft(
    id: r.id,
    name: r.name,
    stopId: r.stopId,
    stopName: r.stopName,
    stopTowards: r.stopTowards,
    stopBuses: stopBuses,
    freeText: r.stopId == null,
    busNumber: r.busNumber,
    patternId: r.patternId,
    walkMin: r.walkMin,
    bufferMin: r.bufferMin,
    leadMin: r.leadMin,
    intervalMin: r.intervalMin,
    busTime: r.busTime,
    mode: switch (r.recurrence) {
      Once() => TripRepeat.once,
      Daily() => TripRepeat.daily,
      Weekdays() => TripRepeat.weekdays,
      Custom() => TripRepeat.custom,
    },
    onceDate: switch (r.recurrence) {
      Once(:final date) => date,
      _ => today,
    },
    customDays: r.recurrence is Custom
        ? r.recurrence.days
        : const {1, 2, 3, 4, 5},
    paused: r.paused,
  );

  /// 0 for a new route.
  final int id;

  /// 0, 1, 2: designs 05, 06, 07.
  final int step;
  final String name;
  final String? stopId;
  final String stopName;
  final String? stopTowards;

  /// Buses at the chosen stop, for the chips; empty when typed by hand.
  final List<String> stopBuses;

  /// The stop and bus were typed ("Roʻyxatda yoʻq").
  final bool freeText;
  final String busNumber;

  /// The bus's direction at the stop (docs/SPEC.md §7, A route's
  /// pattern); null for free text, or until the user picks one of
  /// [patternChoices].
  final String? patternId;

  /// The directions to pick from when the stop serves more than one: the
  /// "Qaysi tomonga?" chips. Empty or one: nothing to ask.
  final List<RoutePattern> patternChoices;

  /// The user still has to say which way.
  bool get needsDirection => patternChoices.length > 1 && patternId == null;
  final int walkMin;
  final int bufferMin;
  final int leadMin;
  final int? intervalMin;

  /// Minutes after midnight; null until the user picks it, so nobody saves
  /// a route at a default time they never chose.
  final int? busTime;
  final TripRepeat mode;

  /// Kept while another mode is picked, so switching back restores it.
  final LocalDate onceDate;
  final Set<int> customDays;
  final bool paused;

  bool get isNew => id == 0;

  Recurrence get recurrence => switch (mode) {
    TripRepeat.once => Once(onceDate),
    TripRepeat.daily => const Daily(),
    TripRepeat.weekdays => const Weekdays(),
    TripRepeat.custom => Custom(customDays),
  };

  /// What the route will be called: the typed name, or "Novza · 51".
  String get effectiveName {
    final typed = name.trim();
    if (typed.isNotEmpty) return typed;
    final stop = stopName.trim();
    final bus = busNumber.trim();
    return [stop, bus].where((s) => s.isNotEmpty).join(' · ');
  }

  BusRoute toRoute() => BusRoute(
    id: id,
    name: effectiveName,
    stopId: freeText ? null : stopId,
    stopName: stopName.trim(),
    stopTowards: freeText ? null : stopTowards,
    busNumber: busNumber.trim(),
    patternId: freeText ? null : patternId,
    busTime: busTime ?? 0,
    walkMin: walkMin,
    bufferMin: bufferMin,
    leadMin: leadMin,
    intervalMin: intervalMin,
    recurrence: recurrence,
    paused: paused,
  );

  /// Problems that stop saving at [now]; empty with a bus time means the
  /// route can be saved.
  Set<RouteProblem> problems(DateTime now) =>
      validateRoute(toRoute(), now: now);

  /// Step 1 is done: a stop and a bus, and a name that fits.
  bool get stopStepDone {
    final p = validateRoute(toRoute(), now: DateTime.utc(2000));
    return !p.contains(RouteProblem.stopMissing) &&
        !p.contains(RouteProblem.busNumberMissing) &&
        !p.contains(RouteProblem.nameTooLong) &&
        !needsDirection;
  }

  bool canSave(DateTime now) => busTime != null && problems(now).isEmpty;

  /// Tapping a day chip: always ends in [TripRepeat.custom] (SPEC §2).
  RouteDraft toggleDay(int weekday) {
    final days = recurrence.toggleDay(weekday).days;
    return copyWith(mode: TripRepeat.custom, customDays: days);
  }

  RouteDraft copyWith({
    int? step,
    String? name,
    Object? stopId = _keep,
    String? stopName,
    Object? stopTowards = _keep,
    List<String>? stopBuses,
    bool? freeText,
    String? busNumber,
    Object? patternId = _keep,
    List<RoutePattern>? patternChoices,
    int? walkMin,
    int? bufferMin,
    int? leadMin,
    Object? intervalMin = _keep,
    Object? busTime = _keep,
    TripRepeat? mode,
    LocalDate? onceDate,
    Set<int>? customDays,
  }) => RouteDraft(
    id: id,
    step: step ?? this.step,
    name: name ?? this.name,
    stopId: identical(stopId, _keep) ? this.stopId : stopId as String?,
    stopName: stopName ?? this.stopName,
    stopTowards: identical(stopTowards, _keep)
        ? this.stopTowards
        : stopTowards as String?,
    stopBuses: stopBuses ?? this.stopBuses,
    freeText: freeText ?? this.freeText,
    busNumber: busNumber ?? this.busNumber,
    patternId: identical(patternId, _keep)
        ? this.patternId
        : patternId as String?,
    patternChoices: patternChoices ?? this.patternChoices,
    walkMin: walkMin ?? this.walkMin,
    bufferMin: bufferMin ?? this.bufferMin,
    leadMin: leadMin ?? this.leadMin,
    intervalMin: identical(intervalMin, _keep)
        ? this.intervalMin
        : intervalMin as int?,
    busTime: identical(busTime, _keep) ? this.busTime : busTime as int?,
    mode: mode ?? this.mode,
    onceDate: onceDate ?? this.onceDate,
    customDays: customDays ?? this.customDays,
    paused: paused,
  );
}
