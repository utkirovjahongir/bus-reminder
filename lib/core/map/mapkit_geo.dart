import 'package:yandex_maps_mapkit_lite/mapkit.dart' as mk;

import '../../domain/geo/geo.dart';

// The one place where our places become MapKit's and back (CLAUDE.md). Both
// put latitude first.

mk.Point toMapkit(GeoPoint p) => mk.Point(latitude: p.lat, longitude: p.lng);

GeoPoint fromMapkit(mk.Point p) => GeoPoint(p.latitude, p.longitude);

/// What the map shows, as a box (its corners, in case the map is rotated).
GeoBox boxOf(mk.VisibleRegion r) => GeoBox.around([
  fromMapkit(r.topLeft),
  fromMapkit(r.topRight),
  fromMapkit(r.bottomLeft),
  fromMapkit(r.bottomRight),
]);
