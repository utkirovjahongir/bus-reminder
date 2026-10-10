import '../arrival/arrival_source.dart';
import '../model/bus_route.dart';
import '../model/occurrence.dart';
import '../model/recurrence.dart';
import '../time/tashkent.dart';
import 'notification_ids.dart';
import 'occurrences.dart';

/// The settings the planner reads (docs/SPEC.md §2).
final class ReminderSettings {
  const ReminderSettings({this.secondReminder = true});

  /// "Hozir chiqing" at leaveAt.
  final bool secondReminder;
}

/// One notification to schedule.
final class PlannedNotification {
  const PlannedNotification({
    required this.kind,
    required this.fireAt,
    required this.occurrence,
  });

  final NotificationKind kind;

  /// UTC.
  final DateTime fireAt;
  final Occurrence occurrence;

  int get id =>
      NotificationIds.of(occurrence.route.id, occurrence.serviceDate, kind);
}

final class ReminderPlan {
  const ReminderPlan({required this.notifications, required this.toArchive});

  /// Sorted by fire time.
  final List<PlannedNotification> notifications;

  /// Ids of `Once` routes whose trip is over.
  final List<int> toArchive;
}

/// Works out every reminder for the coming weeks (docs/SPEC.md §3). Pure and
/// synchronous: same input, same plan.
final class ReminderPlanner {
  const ReminderPlanner();

  /// Days of trips planned ahead, today included.
  static const horizonDays = 28;

  /// Samsung caps an app at 500 alarms; keep headroom.
  static const maxNotifications = 400;

  /// A reminder this close to now is not worth scheduling.
  static const minAhead = Duration(seconds: 5);

  ReminderPlan plan({
    required List<BusRoute> routes,
    Iterable<OccurrenceOverride> overrides = const [],
    required ReminderSettings settings,
    required DateTime now,
    BusTimes busTimes = const RouteBusTimes(),
  }) {
    final index = OverrideIndex(overrides);
    final today = Tashkent.dateOf(now);
    final earliest = now.add(minAhead);
    final planned = <PlannedNotification>[];
    final toArchive = <int>[];

    for (final route in routes) {
      if (route.archivedAt != null) continue;
      if (route.recurrence case Once(:final date)) {
        final minutes = busTimes.busTime(route, date) ?? route.busTime;
        final shift = index.of(route.id, date)?.busShiftMin ?? 0;
        if (!Tashkent.at(date, minutes + shift).isAfter(now)) {
          toArchive.add(route.id);
          continue;
        }
      }
      if (route.paused) continue;

      for (var day = 0; day < horizonDays; day++) {
        final date = today.addDays(day);
        final trip = occurrenceOn(
          route,
          date,
          busTimes: busTimes,
          override: index.of(route.id, date),
        );
        if (trip == null || trip.skipped || trip.left) continue;
        if (trip.remindAt.isAfter(earliest)) {
          planned.add(
            PlannedNotification(
              kind: NotificationKind.remind,
              fireAt: trip.remindAt,
              occurrence: trip,
            ),
          );
        }
        if (settings.secondReminder && trip.leaveAt.isAfter(earliest)) {
          planned.add(
            PlannedNotification(
              kind: NotificationKind.leaveNow,
              fireAt: trip.leaveAt,
              occurrence: trip,
            ),
          );
        }
      }
    }

    planned.sort((a, b) {
      final byTime = a.fireAt.compareTo(b.fireAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    return ReminderPlan(
      notifications: planned.length > maxNotifications
          ? planned.sublist(0, maxNotifications)
          : planned,
      toArchive: toArchive,
    );
  }
}
