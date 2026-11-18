import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/model/route_pattern.dart';
import '../../domain/model/stop.dart';
import '../../domain/model/tap.dart';

/// A saved route whose pattern is known, and where on it the user boards.
@immutable
class RideOption {
  const RideOption(this.route, this.pattern, this.start);

  final BusRoute route;
  final RoutePattern pattern;
  final int start;
}

@immutable
class RideState {
  const RideState({
    this.options = const [],
    this.chosen,
    this.stops = const [],
    this.recorded = const {},
  });

  final List<RideOption> options;
  final RideOption? chosen;

  /// The chosen pattern's stops, null where the data lacks one.
  final List<Stop?> stops;

  /// Stop position → when the user said the bus was there.
  final Map<int, DateTime> recorded;

  RideState copyWith({
    RideOption? chosen,
    List<Stop?>? stops,
    Map<int, DateTime>? recorded,
  }) => RideState(
    options: options,
    chosen: chosen ?? this.chosen,
    stops: stops ?? this.stops,
    recorded: recorded ?? this.recorded,
  );
}

/// Ride recording (docs/SPEC.md §10): while riding, one tap per stop. Each
/// is kept as an "Avtobus oʻtdi" tap with source `ride`, so the formula,
/// the "usually" estimates and the Diagnostika report all see it.
class RideRecorderController extends AsyncNotifier<RideState> {
  @override
  Future<RideState> build() async {
    final patterns = ref.read(patternRepositoryProvider);
    final options = <RideOption>[];
    for (final route in await ref.read(routeRepositoryProvider).current()) {
      final stopId = route.stopId;
      if (stopId == null) continue;
      final pattern = await patterns.forRoute(route);
      if (pattern == null) continue;
      final start = pattern.boardingIndexOf(
        await patterns.currentStopId(stopId),
      );
      if (start != null) options.add(RideOption(route, pattern, start));
    }
    return RideState(options: options);
  }

  Future<void> choose(RideOption option) async {
    final stops = ref.read(stopRepositoryProvider);
    final names = [
      for (final id in option.pattern.stopIds) await stops.byId(id),
    ];
    state = AsyncData(
      state.requireValue.copyWith(chosen: option, stops: names, recorded: {}),
    );
  }

  /// The bus is at stop [index] now.
  Future<void> record(int index, String languageCode) async {
    final s = state.requireValue;
    final option = s.chosen;
    if (option == null) return;
    final now = ref.read(clockProvider).now();
    final stop = s.stops[index];
    await ref
        .read(tapRepositoryProvider)
        .add(
          Tap(
            kind: TapKind.busPassed,
            at: now.toUtc(),
            routeId: option.route.id,
            stopId: option.pattern.stopIds[index],
            patternId: option.pattern.id,
            stopName: stop?.name(languageCode) ?? option.pattern.stopIds[index],
            busNumber: option.pattern.ref,
            source: TapSource.ride,
          ),
        );
    if (!ref.mounted) return;
    state = AsyncData(s.copyWith(recorded: {...s.recorded, index: now}));
  }
}

final rideRecorderProvider =
    AsyncNotifierProvider.autoDispose<RideRecorderController, RideState>(
      RideRecorderController.new,
    );
