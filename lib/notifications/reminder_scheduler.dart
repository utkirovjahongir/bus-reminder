import 'package:clock/clock.dart';

import '../data/repositories/override_repository.dart';
import '../data/repositories/route_repository.dart';
import '../data/settings/settings_repository.dart';
import '../domain/arrival/arrival_source.dart';
import '../domain/planner/notification_ids.dart';
import '../domain/planner/reminder_planner.dart';
import '../domain/time/tashkent.dart';
import '../l10n/generated/app_localizations.dart';
import 'content_hash.dart';
import 'event_log.dart';
import 'notification_gateway.dart';
import 'reminder_content.dart';

final class ReconcileResult {
  const ReconcileResult({
    required this.scheduled,
    required this.cancelled,
    required this.kept,
    required this.failed,
    required this.archived,
    required this.inexact,
  });

  final int scheduled;
  final int cancelled;
  final int kept;
  final int failed;
  final int archived;

  /// Exact alarms are not allowed: reminders may come late (Home banner).
  final bool inexact;

  @override
  String toString() =>
      '+$scheduled −$cancelled =$kept'
      '${failed > 0 ? ' !$failed' : ''}'
      '${archived > 0 ? ' arxiv $archived' : ''}'
      '${inexact ? ' inexact' : ''}';
}

/// Makes Android's scheduled reminders match the plan (docs/SPEC.md §5).
/// Idempotent: running it twice, even from two isolates, ends the same.
final class ReminderScheduler {
  ReminderScheduler({
    required this._routes,
    required this._overrides,
    required this._settings,
    required this._gateway,
    required this._l10nFor,
    this._log,
    this._arrivals = const UserEnteredArrivalSource(),
    this._planner = const ReminderPlanner(),
    this._deviceLanguageCode = 'uz',
    Clock? clock,
  }) : _clock = clock ?? const Clock();

  /// A resume this soon after a run does nothing (unless the exact-alarm
  /// permission changed meanwhile).
  static const staleAfter = Duration(minutes: 1);

  final RouteRepository _routes;
  final OverrideRepository _overrides;
  final SettingsRepository _settings;
  final NotificationGateway _gateway;
  final AppLocalizations Function(String) _l10nFor;
  final EventLog? _log;
  final ArrivalSource _arrivals;
  final ReminderPlanner _planner;
  final String _deviceLanguageCode;
  final Clock _clock;

  Future<ReconcileResult>? _running;
  DateTime? _lastRun;
  bool? _lastExact;

  /// Runs after any run already in progress in this isolate.
  Future<ReconcileResult> reconcile(String reason) {
    final previous = _running;
    final next = () async {
      if (previous != null) {
        // Its caller saw the error; this run starts from fresh data anyway.
        await previous.then((_) {}, onError: (Object _) {});
      }
      return _reconcile(reason);
    }();
    _running = next;
    return next;
  }

  /// For app resume: runs when the last run is stale or the exact-alarm
  /// permission changed (the user may have just granted it).
  Future<ReconcileResult?> reconcileIfStale(String reason) async {
    final exact = await _gateway.canScheduleExact();
    final last = _lastRun;
    final stale = last == null || _clock.now().difference(last) > staleAfter;
    if (!stale && exact == _lastExact) return null;
    return reconcile(reason);
  }

  Future<ReconcileResult> _reconcile(String reason) async {
    final now = _clock.now();
    final today = Tashkent.dateOf(now);
    final settings = await _settings.load(
      deviceLanguageCode: _deviceLanguageCode,
    );
    final exact = await _gateway.canScheduleExact();
    final mode = settings.scheduleMode.allowedWhen(canScheduleExact: exact);
    final routes = await _routes.current();
    final plan = _planner.plan(
      routes: routes,
      overrides: await _overrides.since(today.addDays(-1)),
      settings: ReminderSettings(secondReminder: settings.secondReminder),
      now: now,
      busTimes: await _arrivals.resolve(
        routes,
        today,
        ReminderPlanner.horizonDays,
      ),
    );

    final l10n = _l10nFor(settings.language.name);
    final desired = <int, NotificationRequest>{};
    for (final n in plan.notifications) {
      final request = reminderRequest(
        id: n.id,
        kind: n.kind,
        trip: n.occurrence,
        l10n: l10n,
        sound: settings.sound ? settings.reminderSound : null,
      );
      desired[n.id] = request.withPayload(
        NotificationPayload(
          routeId: n.occurrence.route.id,
          serviceDate: n.occurrence.serviceDate,
          kind: n.kind,
          contentHash: contentHash(requestFingerprint(request, mode)),
        ).encode(),
      );
    }

    // Ids below 1000 are test trips and the like: never ours to touch.
    final pending = {
      for (final p in await _gateway.pending())
        if (p.id >= NotificationIds.firstRouteId) p.id: p,
    };
    var cancelled = 0, kept = 0, scheduled = 0, failed = 0;
    var inexact = mode != settings.scheduleMode;
    for (final id in pending.keys) {
      if (desired.containsKey(id)) continue;
      await _gateway.cancel(id);
      cancelled++;
    }
    for (final MapEntry(key: id, value: request) in desired.entries) {
      if (pending[id]?.payload == request.payload) {
        kept++;
        continue;
      }
      try {
        final used = await _gateway.schedule(request, settings.scheduleMode);
        if (!used.isExact && settings.scheduleMode.isExact) inexact = true;
        scheduled++;
      } on Exception catch (e) {
        failed++;
        await _log?.add('reconcile: #$id qoʻyilmadi: $e');
      }
    }

    await _routes.archive(plan.toArchive, now: now);
    await _overrides.deleteBefore(today.addDays(-2));
    await _settings.markReconciled(now, reason);
    _lastRun = now;
    _lastExact = exact;

    final result = ReconcileResult(
      scheduled: scheduled,
      cancelled: cancelled,
      kept: kept,
      failed: failed,
      archived: plan.toArchive.length,
      inexact: inexact,
    );
    await _log?.add('reconcile ($reason): $result');
    return result;
  }
}
