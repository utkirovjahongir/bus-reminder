import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/map/map_config.dart';
import '../../../core/system/system_info.dart';
import '../../../domain/geo/geo.dart';
import '../../../domain/model/stop.dart';
import 'yandex_stop_map.dart';

/// Camera and marker rules of docs/SPEC.md §7 (Map).
abstract final class StopMapPolicy {
  static const tashkent = GeoPoint(41.3111, 69.2797);
  static const cityZoom = 12.0;
  static const stopZoom = 16.0;

  /// Below this the map asks to zoom in: thousands of rings are noise.
  static const minStopsZoom = 14.0;
  static const maxStops = 150;
  static const locateTimeout = Duration(seconds: 10);

  static bool showsStops(double zoom) => zoom >= minStopsZoom;

  /// Where a chosen stop is shown: closer, never farther than the user had.
  static double zoomFor(double current) =>
      current < stopZoom ? stopZoom : current;
}

/// Location when the map opens (docs/SPEC.md §7): asked by itself only the
/// first time ever, then only through the locate button.
abstract final class StopMapLocation {
  /// Whether the map may show the user right away.
  static Future<bool> onOpen({
    required SystemInfo system,
    required bool askedBefore,
    required Future<void> Function() markAsked,
  }) async {
    if (await system.locationGranted()) return true;
    if (askedBefore) return false;
    await markAsked();
    return system.requestLocation();
  }
}

/// What step 1 gives the map; the Yandex map and the tests' fake take the
/// same, so the step can be tested without MapKit.
class StopMapProps {
  const StopMapProps({
    required this.chosen,
    required this.night,
    required this.top,
    required this.bottom,
    required this.onPick,
    required this.onNightChanged,
  });

  /// The stop picked in search or on the map; the camera follows it.
  final Stop? chosen;
  final bool night;

  /// Logical pixels the search field covers at the top and the stop panel
  /// at the bottom: the chosen stop is centred between them and the map's
  /// own buttons and labels stay clear of both.
  final double top;
  final double bottom;

  final ValueChanged<Stop> onPick;
  final ValueChanged<bool> onNightChanged;
}

typedef StopMapBuilder = Widget Function(StopMapProps props);

/// Null without a MapKit key: step 1 is then search only (docs/SPEC.md §7).
final stopMapBuilderProvider = Provider<StopMapBuilder?>(
  (ref) => MapConfig.hasMap ? (props) => YandexStopMap(props: props) : null,
);
