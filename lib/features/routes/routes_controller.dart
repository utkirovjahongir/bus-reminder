import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';

/// Yoʻnalishlar tab actions; every change reconciles reminders (SPEC §5).
class RoutesController extends Notifier<void> {
  @override
  void build() {}

  Future<void> setPaused(int routeId, bool paused) async {
    await ref
        .read(routeRepositoryProvider)
        .setPaused(routeId, paused, now: clock.now());
    await ref
        .read(reminderSchedulerProvider)
        .reconcile(paused ? 'pauza' : 'davom');
  }

  Future<void> delete(int routeId) async {
    await ref.read(routeRepositoryProvider).delete(routeId);
    await ref.read(reminderSchedulerProvider).reconcile('oʻchirildi');
  }
}

final routesControllerProvider = NotifierProvider<RoutesController, void>(
  RoutesController.new,
);
