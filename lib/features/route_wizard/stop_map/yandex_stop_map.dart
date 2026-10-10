import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:yandex_maps_mapkit_lite/image.dart' as mk_image;
import 'package:yandex_maps_mapkit_lite/init.dart' as mk_init;
import 'package:yandex_maps_mapkit_lite/mapkit.dart' as mk;
import 'package:yandex_maps_mapkit_lite/mapkit_factory.dart';
import 'package:yandex_maps_mapkit_lite/yandex_map.dart';

import '../../../core/di/providers.dart';
import '../../../core/map/map_config.dart';
import '../../../core/map/mapkit_geo.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../domain/geo/geo.dart';
import '../../../domain/model/stop.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../notifications/event_log.dart';
import 'stop_map.dart';
import 'stop_markers.dart';

/// MapKit starts once per process, the first time a map is shown, in the app
/// language (docs/SPEC.md §7). Reminders never wait for it.
Future<void>? _mapkitReady;

Future<void> _startMapkit(String languageCode) =>
    _mapkitReady ??= mk_init.initMapkit(
      apiKey: MapConfig.mapkitKey,
      locale: languageCode == 'ru' ? 'ru_RU' : 'uz_UZ',
    );

/// Tiles kept on the phone: an area seen once is not downloaded again
/// (docs/SPEC.md §7, using MapKit as little as possible).
const _tileCacheBytes = 100 * 1024 * 1024;
bool _cacheSet = false;

/// Yandex's own POIs and transit stops off: the only stops on the map are
/// ours, and nothing Yandex-specific is there to tap.
const _mapStyle = '''
[
  {"tags": {"any": ["poi"]}, "stylers": {"visibility": "off"}},
  {"tags": {"any": ["transit_stop"]}, "stylers": {"visibility": "off"}}
]
''';

/// Step 1's map: our OSM stops as markers on a Yandex basemap, the chosen
/// stop in front, the camera following it (docs/SPEC.md §7, design 05).
/// Display only: no routing, search or geocoder (CLAUDE.md).
class YandexStopMap extends ConsumerStatefulWidget {
  const YandexStopMap({super.key, required this.props});

  final StopMapProps props;

  @override
  ConsumerState<YandexStopMap> createState() => _YandexStopMapState();
}

class _YandexStopMapState extends ConsumerState<YandexStopMap> {
  late final Future<void> _ready = _startMapkit(
    ref.read(appSettingsProvider).language.name,
  );
  late final AppLifecycleListener _lifecycle;

  mk.MapWindow? _window;
  mk.MapObjectCollection? _stopLayer;
  mk_image.ImageProvider? _sign;
  mk.PlacemarkMapObject? _chosenMark;
  final _marks = <String, mk.PlacemarkMapObject>{};
  final _stops = <String, Stop>{};
  int _loads = 0;
  bool _zoomedOut = false;

  // MapKit keeps weak references to listeners: these fields hold them.
  late final _camera = _CameraListener(_onCameraMoved);
  late final _taps = _TapListener(_onMarkTap);
  late final _size = _SizeListener(_applyInsets);
  late final _userObjects = _UserObjectListener(_styleUser);
  mk_image.ImageProvider? _userDot;
  mk.UserLocationLayer? _userLayer;
  mk.LocationManager? _locationManager;
  _LocationListener? _location;
  Timer? _locateTimeout;

  String? _note;
  Timer? _noteTimer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_window != null) mapkit.onStart();
      },
      onPause: () {
        if (_window != null) mapkit.onStop();
      },
    );
  }

  @override
  void dispose() {
    _locateTimeout?.cancel();
    _noteTimer?.cancel();
    if (_location case final listener?) {
      _locationManager?.unsubscribe(listener);
    }
    _window?.map.removeCameraListener(_camera);
    _lifecycle.dispose();
    if (_window != null) mapkit.onStop();
    super.dispose();
  }

  @override
  void didUpdateWidget(YandexStopMap old) {
    super.didUpdateWidget(old);
    final p = widget.props;
    final o = old.props;
    final window = _window;
    if (window == null) return;
    if (p.night != o.night) window.map.nightModeEnabled = p.night;
    if (p.top != o.top || p.bottom != o.bottom) {
      _applyInsets();
    }
    if (p.chosen?.id != o.chosen?.id) {
      unawaited(_showChosen());
      if (p.chosen case final stop?) {
        _move(
          stop.point,
          StopMapPolicy.zoomFor(window.map.cameraPosition.zoom),
        );
      }
    }
  }

  // ── Map setup ──────────────────────────────────────────────────────────

  void _onMapCreated(mk.MapWindow window) {
    _window = window;
    mapkit.onStart();
    final map = window.map
      ..nightModeEnabled = widget.props.night
      ..rotateGesturesEnabled = false
      ..tiltGesturesEnabled = false;
    map.logo.setAlignment(
      const mk.LogoAlignment(
        mk.LogoHorizontalAlignment.Right,
        mk.LogoVerticalAlignment.Bottom,
      ),
    );
    final log = ref.read(eventLogProvider);
    if (!map.setMapStyle(_mapStyle)) unawaited(log.add('xarita: uslub yoʻq'));
    _limitTileCache(log);
    unawaited(ref.read(appSettingsProvider.notifier).countMapOpen());
    unawaited(log.add('xarita: ochildi'));
    window.addSizeChangedListener(_size);
    _applyInsets();
    _stopLayer = map.mapObjects.addCollection()..addTapListener(_taps);
    map.addCameraListener(_camera);
    unawaited(_start());
  }

  /// Once per process; the result goes to the event log.
  void _limitTileCache(EventLog log) {
    if (_cacheSet) return;
    _cacheSet = true;
    String mb(int? bytes) => '${((bytes ?? 0) / 1048576).round()} MB';
    final storage = mapkit.storageManager;
    storage.setMaxTileStorageSize(
      mk.StorageManagerSizeListener(
        // Read the limit back, so the log shows what MapKit really keeps.
        onSuccess: (_) => storage.maxTileStorageSize(
          mk.StorageManagerSizeListener(
            onSuccess: (limit) =>
                unawaited(log.add('xarita: kesh chegarasi ${mb(limit)}')),
            onError: (error) =>
                unawaited(log.add('xarita: kesh xatosi $error')),
          ),
        ),
        onError: (error) => unawaited(log.add('xarita: kesh xatosi $error')),
      ),
      limit: _tileCacheBytes,
    );
  }

  Future<void> _start() async {
    final sign = await StopMarkers.stop(_dpr);
    final dot = await StopMarkers.user(_dpr);
    _sign = mk_image.ImageProvider(() => sign.image, id: 'vaqtida-stop-sign');
    _userDot = mk_image.ImageProvider(() => dot.image, id: 'vaqtida-user');
    if (!mounted) return;
    final chosen = widget.props.chosen;
    if (chosen != null) {
      _move(chosen.point, StopMapPolicy.stopZoom, animate: false);
      await _showChosen();
    } else {
      _move(StopMapPolicy.tashkent, StopMapPolicy.cityZoom, animate: false);
    }
    await _loadStops();
    if (!mounted) return;
    final allowed = await StopMapLocation.onOpen(
      system: ref.read(systemInfoProvider),
      askedBefore: ref.read(appSettingsProvider).locationAsked,
      markAsked: ref.read(appSettingsProvider.notifier).markLocationAsked,
    );
    // Editing a route opens at its stop: the user is shown, not flown to.
    if (allowed && mounted) await _locate(quiet: true, fly: chosen == null);
  }

  /// MapKit's arrow becomes design 05's dot, with a faint accuracy circle.
  void _styleUser(mk.UserLocationView view) {
    final dot = _userDot;
    if (dot == null) return;
    const style = mk.IconStyle(zIndex: 20);
    view.pin.setIconWithStyle(dot, style);
    view.arrow.setIconWithStyle(dot, style);
    view.accuracyCircle
      ..fillColor = AppColors.tile.withValues(alpha: 0.12)
      ..strokeColor = AppColors.tile.withValues(alpha: 0)
      ..strokeWidth = 0;
  }

  double get _dpr => MediaQuery.devicePixelRatioOf(context);

  /// Keeps the chosen stop between the search field and the panel, and the
  /// Yandex logo above the panel (it must stay visible).
  void _applyInsets() {
    final window = _window;
    if (window == null || !mounted) return;
    final dpr = _dpr;
    final width = window.width().toDouble();
    final height = window.height().toDouble();
    final top = widget.props.top * dpr;
    final bottom = widget.props.bottom * dpr;
    if (width > 0 && height - top - bottom > 80 * dpr) {
      window.focusRect = mk.ScreenRect(
        mk.ScreenPoint(x: 0, y: top),
        mk.ScreenPoint(x: width, y: height - bottom),
      );
    }
    window.map.logo.setPadding(
      mk.LogoPadding(
        horizontalPadding: (12 * dpr).round(),
        verticalPadding: (bottom + 10 * dpr).round(),
      ),
    );
  }

  void _move(GeoPoint target, double zoom, {bool animate = true}) {
    _window?.map.move(
      mk.CameraPosition(toMapkit(target), zoom: zoom, azimuth: 0, tilt: 0),
      animation: animate
          ? const mk.Animation(type: mk.AnimationType.Smooth, duration: 0.6)
          : const mk.Animation(),
    );
  }

  // ── Stops ──────────────────────────────────────────────────────────────

  void _onCameraMoved(mk.CameraPosition position, bool finished) {
    if (finished) unawaited(_loadStops());
  }

  /// The stops inside the visible region, nearest the centre first; none
  /// below the zoom where they would be noise.
  Future<void> _loadStops() async {
    final window = _window;
    final layer = _stopLayer;
    final sign = _sign;
    if (window == null || layer == null || sign == null || !mounted) return;
    final load = ++_loads;
    final show = StopMapPolicy.showsStops(window.map.cameraPosition.zoom);
    if (show == _zoomedOut) setState(() => _zoomedOut = !show);
    if (!show) {
      layer.clear();
      _marks.clear();
      _stops.clear();
      return;
    }
    final stops = await ref
        .read(stopRepositoryProvider)
        .inBox(boxOf(window.map.visibleRegion), limit: StopMapPolicy.maxStops);
    if (!mounted || load != _loads) return;
    final chosenId = widget.props.chosen?.id;
    final wanted = {
      for (final s in stops)
        if (s.id != chosenId) s.id: s,
    };
    for (final id in [..._marks.keys]) {
      if (!wanted.containsKey(id)) {
        layer.remove(_marks.remove(id)!);
        _stops.remove(id);
      }
    }
    for (final stop in wanted.values) {
      if (_marks.containsKey(stop.id)) continue;
      _marks[stop.id] = layer.addPlacemarkWithImageStyle(
        toMapkit(stop.point),
        sign,
        const mk.IconStyle(),
      )..userData = stop.id;
      _stops[stop.id] = stop;
    }
  }

  void _onMarkTap(String id) {
    if (_stops[id] case final stop?) widget.props.onPick(stop);
  }

  /// The chosen stop: a yellow sign under its name, in front of the others.
  Future<void> _showChosen() async {
    final window = _window;
    if (window == null) return;
    final chosen = widget.props.chosen;
    if (chosen == null) {
      if (_chosenMark case final mark?) window.map.mapObjects.remove(mark);
      _chosenMark = null;
      return;
    }
    final language = ref.read(appSettingsProvider).language.name;
    final marker = await StopMarkers.chosen(chosen.name(language), _dpr);
    if (!mounted || widget.props.chosen?.id != chosen.id) return;
    final image = mk_image.ImageProvider(
      () => marker.image,
      id: 'vaqtida-chosen-${chosen.id}-$language',
    );
    final style = mk.IconStyle(anchor: marker.anchor, zIndex: 10);
    final point = toMapkit(chosen.point);
    if (_chosenMark case final mark?) {
      mark
        ..geometry = point
        ..setIconWithStyle(image, style);
    } else {
      _chosenMark = window.map.mapObjects.addPlacemarkWithImageStyle(
        point,
        image,
        style,
      );
    }
    if (_marks.remove(chosen.id) case final mark?) _stopLayer?.remove(mark);
  }

  // ── Location (optional) ────────────────────────────────────────────────

  /// Asks for location if needed, shows the user's dot and, with [fly],
  /// moves there. [quiet]: on opening, location already allowed, no notes.
  Future<void> _locate({bool quiet = false, bool fly = true}) async {
    final l10n = AppLocalizations.of(context);
    final system = ref.read(systemInfoProvider);
    if (!quiet &&
        !await system.locationGranted() &&
        !await system.requestLocation()) {
      _say(l10n.mapLocationDenied);
      return;
    }
    final window = _window;
    if (window == null || !mounted) return;
    _userLayer ??= mapkit.createUserLocationLayer(window)
      ..setObjectListener(_userObjects)
      ..setVisible(true);
    if (!fly) return; // the layer follows the user by itself

    if (mk.LocationManagerUtils.lastKnownLocation case final last?) {
      _move(fromMapkit(last.position), StopMapPolicy.stopZoom);
    }
    final manager = _locationManager ??= mapkit.createLocationManager();
    if (_location case final old?) manager.unsubscribe(old);
    final listener = _location = _LocationListener((location) {
      _locateTimeout?.cancel();
      if (mounted) _move(fromMapkit(location.position), StopMapPolicy.stopZoom);
    });
    manager.requestSingleUpdate(listener);
    _locateTimeout?.cancel();
    _locateTimeout = Timer(StopMapPolicy.locateTimeout, () {
      manager.unsubscribe(listener);
      if (!quiet && mounted) _say(l10n.mapLocationUnavailable);
    });
  }

  void _say(String note) {
    _noteTimer?.cancel();
    setState(() => _note = note);
    _noteTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _note = null);
    });
  }

  // ── Widgets ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = widget.props;
    return ColoredBox(
      color: p.night ? AppColors.surface : const Color(0xFFE9EBE4),
      child: FutureBuilder<void>(
        future: _ready,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.mapFailed,
                  textAlign: TextAlign.center,
                  style: AppText.cardBody,
                ),
              ),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox.expand();
          }
          return Stack(
            children: [
              Positioned.fill(child: YandexMap(onMapCreated: _onMapCreated)),
              // OSM credit (SPEC §7): the markers are OpenStreetMap's.
              Positioned(
                left: 12,
                bottom: p.bottom + 10,
                child: _Label(text: l10n.mapOsmCredit, night: p.night),
              ),
              Positioned(
                right: 12,
                bottom: p.bottom + 40,
                child: Column(
                  children: [
                    _MapButton(
                      icon: p.night ? AppIcons.sun : AppIcons.moon,
                      label: p.night ? l10n.mapDay : l10n.mapNight,
                      night: p.night,
                      onTap: () => p.onNightChanged(!p.night),
                    ),
                    const SizedBox(height: 10),
                    _MapButton(
                      icon: AppIcons.locate,
                      label: l10n.mapLocate,
                      night: p.night,
                      onTap: _locate,
                    ),
                  ],
                ),
              ),
              if (_zoomedOut)
                Positioned(
                  top: p.top,
                  bottom: p.bottom,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: _Label(
                        text: l10n.mapZoomIn,
                        night: p.night,
                        large: true,
                      ),
                    ),
                  ),
                ),
              if (_note case final note?)
                Positioned(
                  top: p.top + 8,
                  left: 16,
                  right: 16,
                  child: _Label(text: note, night: p.night, large: true),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A round 44 dp button on the map: day/night and "where am I".
class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.label,
    required this.night,
    required this.onTap,
  });

  final AppIcons icon;
  final String label;
  final bool night;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: night ? AppColors.surface : AppColors.text,
        shape: CircleBorder(
          side: BorderSide(color: night ? AppColors.border : AppColors.text),
        ),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: AppIcon(
                icon,
                size: 22,
                color: night ? AppColors.text : AppColors.onLight,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small pill on the map: the OSM credit, the zoom hint, a note.
class _Label extends StatelessWidget {
  const _Label({required this.text, required this.night, this.large = false});

  final String text;
  final bool night;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: large
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 9)
          : const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: (night ? AppColors.bg : AppColors.text).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(large ? 14 : 8),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.cardBody.copyWith(
          fontSize: large ? 14 : 11,
          color: night ? AppColors.text : AppColors.onLight,
        ),
      ),
    );
  }
}

final class _CameraListener implements mk.MapCameraListener {
  _CameraListener(this._onMoved);

  final void Function(mk.CameraPosition position, bool finished) _onMoved;

  @override
  void onCameraPositionChanged(
    mk.Map map,
    mk.CameraPosition cameraPosition,
    mk.CameraUpdateReason cameraUpdateReason,
    bool finished,
  ) => _onMoved(cameraPosition, finished);
}

final class _TapListener implements mk.MapObjectTapListener {
  _TapListener(this._onTap);

  final void Function(String stopId) _onTap;

  @override
  bool onMapObjectTap(mk.MapObject mapObject, mk.Point point) {
    final id = mapObject.userData;
    if (id is! String) return false;
    _onTap(id);
    return true;
  }
}

final class _SizeListener implements mk.MapSizeChangedListener {
  _SizeListener(this._onChanged);

  final VoidCallback _onChanged;

  @override
  void onMapWindowSizeChanged(
    mk.MapWindow mapWindow,
    int newWidth,
    int newHeight,
  ) => _onChanged();
}

final class _LocationListener implements mk.LocationListener {
  _LocationListener(this._onLocation);

  final void Function(mk.Location location) _onLocation;

  @override
  void onLocationUpdated(mk.Location location) => _onLocation(location);

  @override
  void onLocationStatusUpdated(mk.LocationStatus status) {}
}

final class _UserObjectListener implements mk.UserLocationObjectListener {
  _UserObjectListener(this._onAdded);

  final void Function(mk.UserLocationView view) _onAdded;

  @override
  void onObjectAdded(mk.UserLocationView view) => _onAdded(view);

  @override
  void onObjectRemoved(mk.UserLocationView view) {}

  @override
  void onObjectUpdated(mk.UserLocationView view, mk.ObjectEvent event) {}
}
