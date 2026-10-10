import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/time/local_date.dart';

/// Route actions outside the wizard; every change reconciles reminders
/// (SPEC §5).
class RoutesController extends Notifier<void> {
  @override
  void build() {}

  DateTime get _now => ref.read(clockProvider).now();

  Future<void> setPaused(int routeId, bool paused) async {
    await ref
        .read(routeRepositoryProvider)
        .setPaused(routeId, paused, now: _now);
    await ref
        .read(reminderSchedulerProvider)
        .reconcile(paused ? 'pauza' : 'davom');
  }

  Future<void> delete(int routeId) async {
    await ref.read(routeRepositoryProvider).delete(routeId);
    await ref.read(reminderSchedulerProvider).reconcile('oʻchirildi');
  }

  /// A one-time route back from the archive, for [date].
  Future<void> restore(int routeId, LocalDate date) async {
    await ref.read(routeRepositoryProvider).restore(routeId, date, now: _now);
    await ref.read(reminderSchedulerProvider).reconcile('arxivdan qaytdi');
  }
}

final routesControllerProvider = NotifierProvider<RoutesController, void>(
  RoutesController.new,
);

/// One-time routes after their trip, newest first.
final archivedRoutesProvider = StreamProvider.autoDispose<List<BusRoute>>(
  (ref) => ref.watch(routeRepositoryProvider).watchArchived(),
);
