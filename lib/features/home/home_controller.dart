import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../domain/home/home_state.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/model/occurrence.dart';
import '../../domain/model/tap.dart';
import '../../domain/time/tashkent.dart';

/// Now, then again on every minute boundary, so the countdown changes
/// with the clock (SPEC §6). Home invalidates it on resume.
final minuteTickProvider = StreamProvider.autoDispose<DateTime>((ref) {
  final controller = StreamController<DateTime>();
  Timer? timer;
  void tick() {
    final now = ref.read(clockProvider).now();
    controller.add(now);
    final past = now.second * 1000 + now.millisecond;
    timer = Timer(Duration(milliseconds: 60000 - past), tick);
  }

  tick();
  ref.onDispose(() {
    timer?.cancel();
    unawaited(controller.close());
  });
  return controller.stream;
});

/// Routes not archived, live from the database.
final currentRoutesProvider = StreamProvider.autoDispose<List<BusRoute>>(
  (ref) => ref.watch(routeRepositoryProvider).watchCurrent(),
);

/// Trip overrides from yesterday on (a bus moved past midnight belongs to
/// yesterday).
final recentOverridesProvider =
    StreamProvider.autoDispose<List<OccurrenceOverride>>((ref) {
      final today = Tashkent.dateOf(ref.read(clockProvider).now());
      return ref
          .watch(overrideRepositoryProvider)
          .watchSince(today.addDays(-1));
    });

/// Everything Home draws, computed from the three streams.
@immutable
class HomeView {
  const HomeView({
    required this.state,
    required this.routes,
    required this.overrides,
    required this.now,
  });

  final HomeState state;
  final List<BusRoute> routes;
  final List<OccurrenceOverride> overrides;
  final DateTime now;

  /// The next trip of one route, for the list.
  HomeState of(BusRoute route) =>
      resolveHomeState(routes: [route], overrides: overrides, now: now);
}

final homeViewProvider = Provider.autoDispose<HomeView?>((ref) {
  final routes = ref.watch(currentRoutesProvider).value;
  final overrides = ref.watch(recentOverridesProvider).value;
  final now = ref.watch(minuteTickProvider).value;
  if (routes == null || overrides == null || now == null) return null;
  return HomeView(
    state: resolveHomeState(routes: routes, overrides: overrides, now: now),
    routes: routes,
    overrides: overrides,
    now: now,
  );
});

/// Home's buttons; the database streams redraw the screen afterwards.
class HomeController extends Notifier<bool> {
  /// The state is whether the battery banner was dismissed this session.
  @override
  bool build() => false;

  void dismissBatteryBanner() => state = true;

  Future<void> left(Occurrence trip) =>
      ref.read(tripServiceProvider).left(trip, source: TapSource.home);

  Future<void> busPassed(Occurrence trip) =>
      ref.read(tripServiceProvider).busPassed(trip, source: TapSource.home);

  Future<Occurrence> nextBus(Occurrence trip) =>
      ref.read(tripServiceProvider).nextBus(trip);
}

final homeControllerProvider = NotifierProvider<HomeController, bool>(
  HomeController.new,
);
