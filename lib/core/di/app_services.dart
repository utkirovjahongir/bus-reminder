import 'package:clock/clock.dart';

import '../../data/db/app_database.dart';
import '../../data/live/live_arrivals.dart';
import '../../data/live/local_tap_feed.dart';
import '../../data/repositories/override_repository.dart';
import '../../data/repositories/pattern_repository.dart';
import '../../data/repositories/route_repository.dart';
import '../../data/repositories/stop_repository.dart';
import '../../data/repositories/tap_repository.dart';
import '../../data/settings/settings_repository.dart';
import '../../notifications/event_log.dart';
import '../../notifications/notification_gateway.dart';
import '../../notifications/notification_responder.dart';
import '../../notifications/reminder_scheduler.dart';
import '../../notifications/trip_service.dart';

/// The plain-Dart object graph, built once per isolate: in main() for the
/// app (Riverpod providers expose it) and in the notification background
/// isolate, which has no ProviderScope.
final class AppServices {
  factory AppServices({
    required AppDatabase db,
    required NotificationGateway gateway,
    required EventLog log,
    required String deviceLanguageCode,
    Clock clock = const Clock(),
  }) {
    final settings = SettingsRepository(db);
    final routes = RouteRepository(db);
    final overrides = OverrideRepository(db);
    final taps = TapRepository(db);
    final patterns = PatternRepository(db);
    final scheduler = ReminderScheduler(
      routes: routes,
      overrides: overrides,
      settings: settings,
      gateway: gateway,
      l10nFor: l10nForCode,
      log: log,
      deviceLanguageCode: deviceLanguageCode,
      clock: clock,
    );
    final trips = TripService(
      routes: routes,
      overrides: overrides,
      taps: taps,
      patterns: patterns,
      scheduler: scheduler,
      clock: clock,
    );
    return AppServices._(
      db: db,
      gateway: gateway,
      log: log,
      settings: settings,
      routes: routes,
      overrides: overrides,
      taps: taps,
      stops: StopRepository(db, settings),
      patterns: patterns,
      arrivals: LiveArrivals(
        patterns: patterns,
        feed: LocalTapFeed(taps, dataVersion: settings.stopsDataVersion),
      ),
      scheduler: scheduler,
      trips: trips,
      responder: NotificationResponder(
        gateway: gateway,
        log: log,
        l10nFor: l10nForCode,
        trips: trips,
        currentLanguage: () async =>
            (await settings.load(deviceLanguageCode: deviceLanguageCode))
                .language
                .name,
        clock: clock,
      ),
    );
  }

  const AppServices._({
    required this.db,
    required this.gateway,
    required this.log,
    required this.settings,
    required this.routes,
    required this.overrides,
    required this.taps,
    required this.stops,
    required this.patterns,
    required this.arrivals,
    required this.scheduler,
    required this.trips,
    required this.responder,
  });

  final AppDatabase db;
  final NotificationGateway gateway;
  final EventLog log;
  final SettingsRepository settings;
  final RouteRepository routes;
  final OverrideRepository overrides;
  final TapRepository taps;
  final StopRepository stops;
  final PatternRepository patterns;
  final LiveArrivals arrivals;
  final ReminderScheduler scheduler;
  final TripService trips;
  final NotificationResponder responder;
}
