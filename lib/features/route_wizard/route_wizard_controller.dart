import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/model/stop.dart';
import '../../domain/time/local_date.dart';
import '../../domain/time/tashkent.dart';
import 'route_draft.dart';

/// The add/edit wizard (designs 05–07). The argument is the route id; 0
/// starts a new route from the settings' defaults.
class RouteWizardController extends AsyncNotifier<RouteDraft> {
  RouteWizardController(this.routeId);

  final int routeId;

  @override
  Future<RouteDraft> build() async {
    final today = Tashkent.dateOf(ref.read(clockProvider).now());
    if (routeId == 0) {
      final s = ref.read(appSettingsProvider);
      return RouteDraft.fresh(
        bufferMin: s.defaultBufferMin,
        leadMin: s.defaultLeadMin,
        today: today,
      );
    }
    final route = await ref.read(routeRepositoryProvider).byId(routeId);
    if (route == null) throw StateError('No route $routeId');
    final stopId = route.stopId;
    final stop = stopId == null
        ? null
        : await ref.read(stopRepositoryProvider).byId(stopId);
    return _withDirection(
      RouteDraft.fromRoute(
        route,
        stopBuses: stop?.buses ?? const [],
        today: today,
      ),
    );
  }

  /// [d] with the directions its stop and bus offer: one is picked
  /// silently; with more, the saved one stays if it still exists (or one
  /// going the same way), else the user picks (docs/SPEC.md §7).
  Future<RouteDraft> _withDirection(RouteDraft d) async {
    final stopId = d.stopId;
    if (d.freeText || stopId == null || d.busNumber.trim().isEmpty) {
      return d.copyWith(patternId: null, patternChoices: const []);
    }
    final patterns = ref.read(patternRepositoryProvider);
    final choices = await patterns.choices(stopId, d.busNumber);
    String? id;
    if (choices.length == 1) {
      id = choices.single.id;
    } else if (d.patternId case final saved?) {
      final same = choices.where((p) => p.id == saved).firstOrNull;
      if (same != null) {
        id = same.id;
      } else if (await patterns.byId(saved) case final old?) {
        id = choices.where((p) => p.toUz == old.toUz).firstOrNull?.id;
      }
    }
    return d.copyWith(patternId: id, patternChoices: choices);
  }

  /// Looks up the directions after the stop or the bus changed; drops the
  /// answer if they changed again meanwhile.
  Future<void> _resolveDirection() async {
    final asked = _draft;
    final found = await _withDirection(asked);
    if (!ref.mounted) return;
    final now = _draft;
    if (now.stopId != asked.stopId ||
        now.busNumber != asked.busNumber ||
        now.freeText != asked.freeText) {
      return;
    }
    _set(
      now.copyWith(
        patternId: found.patternId,
        patternChoices: found.patternChoices,
      ),
    );
  }

  /// "Qaysi tomonga?": one of the draft's direction chips.
  void setPattern(String id) => _set(_draft.copyWith(patternId: id));

  RouteDraft get _draft => state.requireValue;

  void _set(RouteDraft draft) => state = AsyncData(draft);

  void setName(String name) => _set(_draft.copyWith(name: name));

  /// A stop from the list: its name and direction in the app language, its
  /// buses as chips; the bus stays if it calls here, or is the only one.
  void pickStop(Stop stop, String languageCode) {
    final bus = _draft.busNumber;
    _set(
      _draft.copyWith(
        stopId: stop.id,
        stopName: stop.name(languageCode),
        stopTowards: stop.towards(languageCode),
        stopBuses: stop.buses,
        freeText: false,
        busNumber: stop.buses.contains(bus)
            ? bus
            : (stop.buses.length == 1 ? stop.buses.first : ''),
        patternId: null,
        patternChoices: const [],
      ),
    );
    _resolveDirection();
  }

  void clearStop() => _set(
    _draft.copyWith(
      stopId: null,
      stopName: '',
      stopTowards: null,
      stopBuses: const [],
      freeText: false,
      busNumber: '',
      patternId: null,
      patternChoices: const [],
    ),
  );

  /// "Roʻyxatda yoʻq": the stop and the bus are typed.
  void useFreeText() => _set(
    _draft.copyWith(
      stopId: null,
      stopTowards: null,
      stopBuses: const [],
      freeText: true,
      patternId: null,
      patternChoices: const [],
    ),
  );

  void setStopName(String name) => _set(_draft.copyWith(stopName: name));

  void setBus(String bus) {
    if (bus == _draft.busNumber) return;
    _set(
      _draft.copyWith(
        busNumber: bus,
        patternId: null,
        patternChoices: const [],
      ),
    );
    _resolveDirection();
  }

  void setWalk(int minutes) => _set(
    _draft.copyWith(
      walkMin: minutes.clamp(RouteLimits.walkMin, RouteLimits.walkMax),
    ),
  );

  void setBuffer(int minutes) => _set(
    _draft.copyWith(
      bufferMin: minutes.clamp(RouteLimits.bufferMin, RouteLimits.bufferMax),
    ),
  );

  void setLead(int minutes) => _set(
    _draft.copyWith(
      leadMin: minutes.clamp(RouteLimits.leadMin, RouteLimits.leadMax),
    ),
  );

  /// Null: "Bilmayman" (Keyingi avtobus then moves by 15).
  void setInterval(int? minutes) => _set(
    _draft.copyWith(
      intervalMin: minutes?.clamp(
        RouteLimits.intervalMin,
        RouteLimits.intervalMax,
      ),
    ),
  );

  void setMode(TripRepeat mode) => _set(_draft.copyWith(mode: mode));

  void toggleDay(int weekday) => _set(_draft.toggleDay(weekday));

  void setOnceDate(LocalDate date) => _set(_draft.copyWith(onceDate: date));

  void setBusTime(int minutes) => _set(_draft.copyWith(busTime: minutes));

  void next() => _set(_draft.copyWith(step: (_draft.step + 1).clamp(0, 2)));

  /// False on the first step: the screen closes instead.
  bool back() {
    if (_draft.step == 0) return false;
    _set(_draft.copyWith(step: _draft.step - 1));
    return true;
  }

  /// Saves and reconciles reminders; null when the draft cannot be saved.
  Future<int?> save() async {
    final now = ref.read(clockProvider).now();
    final draft = _draft;
    if (!draft.canSave(now)) return null;
    final id = await ref
        .read(routeRepositoryProvider)
        .save(draft.toRoute(), now: now);
    await ref
        .read(reminderSchedulerProvider)
        .reconcile(draft.isNew ? 'yangi yoʻnalish' : 'yoʻnalish oʻzgardi');
    return id;
  }
}

final routeWizardProvider = AsyncNotifierProvider.autoDispose
    .family<RouteWizardController, RouteDraft, int>(RouteWizardController.new);

/// Stops matching a query, for step 1.
final stopSearchProvider = FutureProvider.autoDispose
    .family<List<Stop>, String>(
      (ref, query) => ref.read(stopRepositoryProvider).search(query),
    );

/// Whether any stops are bundled yet (Phase 6 fills the list).
final stopsAvailableProvider = FutureProvider.autoDispose<bool>(
  (ref) async => await ref.read(stopRepositoryProvider).count() > 0,
);

/// The chosen stop with its place, for the map (step 1).
final stopByIdProvider = FutureProvider.autoDispose.family<Stop?, String>(
  (ref, id) => ref.read(stopRepositoryProvider).byId(id),
);
