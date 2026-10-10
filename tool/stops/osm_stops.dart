/// Turns an Overpass answer (bus routes of Tashkent, their member nodes,
/// platform ways with centres, named bus_stop nodes) into the stops asset of
/// docs/SPEC.md §7. Plain Dart: `tool/stops/import_osm.dart` runs it, the
/// tests feed it small hand-made answers.
library;

import 'dart:math' as math;

/// Roles a route member has when it is where the bus stops.
const _stopRoles = {'stop', 'stop_entry_only', 'stop_exit_only'};
const _platformRoles = {
  'platform',
  'platform_entry_only',
  'platform_exit_only',
};

typedef Json = Map<String, Object?>;

class _Element {
  _Element(this.key, this.lat, this.lng, this.tags);

  /// `n123` or `w456`.
  final String key;
  final double? lat;
  final double? lng;
  final Map<String, String> tags;

  String? get nameUz => tags['name:uz'] ?? tags['name'];
  String? get nameRu => tags['name:ru'] ?? tags['name'];
}

class _Place {
  final buses = <String>{};

  /// Votes for the direction: (uz, ru) of each route's `to`.
  final towards = <(String, String?)>[];
}

/// The asset as a JSON-ready map.
Json buildStops(
  Json overpass, {
  required int dataVersion,
  required String generatedAt,
  Json overrides = const {},
}) {
  final elements = <String, _Element>{};
  final routes = <Json>[];
  for (final e in (overpass['elements'] as List).cast<Json>()) {
    final tags = {
      for (final MapEntry(:key, :value)
          in ((e['tags'] as Map?) ?? const {}).entries)
        key as String: value.toString(),
    };
    switch (e['type']) {
      case 'node':
        elements['n${e['id']}'] = _Element(
          'n${e['id']}',
          (e['lat'] as num?)?.toDouble(),
          (e['lon'] as num?)?.toDouble(),
          tags,
        );
      case 'way':
        final center = e['center'] as Map?;
        elements['w${e['id']}'] = _Element(
          'w${e['id']}',
          (center?['lat'] as num?)?.toDouble(),
          (center?['lon'] as num?)?.toDouble(),
          tags,
        );
      case 'relation' when tags['route'] == 'bus' && tags['ref'] != null:
        routes.add({...e, 'tags': tags});
    }
  }

  // Pass 1: walk each route; a stop followed by its platform counts as the
  // platform (where people stand), and remembers the pair.
  final places = <String, _Place>{};
  final stopToPlatform = <String, String>{};
  final platformToStop = <String, String>{};
  final stopOnly = <(String, String, (String, String?)?)>[];
  for (final route in routes) {
    final tags = route['tags'] as Map<String, String>;
    final ref = normalizeBusRef(tags['ref']!);
    final toUzRaw = tags['to:uz'] ?? tags['to'];
    final toUz = toUzRaw == null ? null : uzLatin(toUzRaw);
    final vote = toUz == null ? null : (toUz, tags['to:ru']);
    final members = ((route['members'] as List?) ?? const []).cast<Json>();
    for (var i = 0; i < members.length; i++) {
      final m = members[i];
      final role = m['role'] as String? ?? '';
      final key = '${m['type'] == 'way' ? 'w' : 'n'}${m['ref']}';
      if (!elements.containsKey(key)) continue;
      if (_stopRoles.contains(role)) {
        final next = i + 1 < members.length ? members[i + 1] : null;
        final nextRole = next?['role'] as String? ?? '';
        final nextKey = next == null
            ? null
            : '${next['type'] == 'way' ? 'w' : 'n'}${next['ref']}';
        if (nextKey != null &&
            _platformRoles.contains(nextRole) &&
            elements.containsKey(nextKey)) {
          stopToPlatform[key] = nextKey;
          platformToStop[nextKey] = key;
          _serve(places, nextKey, ref, vote);
          i++; // the platform is handled
        } else {
          stopOnly.add((key, ref, vote));
        }
      } else if (_platformRoles.contains(role)) {
        _serve(places, key, ref, vote);
      }
    }
  }
  // Pass 2: a stop listed without its platform joins that platform when
  // another route paired them.
  for (final (key, ref, vote) in stopOnly) {
    _serve(places, stopToPlatform[key] ?? key, ref, vote);
  }

  // Named bus_stop nodes no route uses: still worth finding by name.
  for (final e in elements.values) {
    if (e.key.startsWith('n') &&
        e.tags['highway'] == 'bus_stop' &&
        !places.containsKey(e.key) &&
        !stopToPlatform.containsKey(e.key)) {
      places[e.key] = _Place();
    }
  }

  final stops = <String, Json>{};
  for (final MapEntry(key: key, value: place) in places.entries) {
    final e = elements[key]!;
    final partner = elements[platformToStop[key] ?? stopToPlatform[key]];
    final uz = e.nameUz ?? partner?.nameUz;
    final ru = e.nameRu ?? partner?.nameRu;
    if (uz == null || ru == null || e.lat == null || e.lng == null) continue;
    final towards = _mostCommon(place.towards);
    stops['osm:$key'] = {
      'id': 'osm:$key',
      'name': {'uz': uzLatin(uz.trim()), 'ru': ru.trim()},
      'towards': ?towards,
      'lat': _round(e.lat!),
      'lng': _round(e.lng!),
      'buses': (place.buses.toList()..sort(compareBusNumbers)),
    };
  }

  _dropDoubles(stops);
  _applyOverrides(stops, overrides);
  final sorted = stops.keys.toList()..sort();
  return {
    'dataVersion': dataVersion,
    'generatedAt': generatedAt,
    'license': 'ODbL-1.0, © OpenStreetMap contributors',
    'stops': [for (final id in sorted) stops[id]],
  };
}

void _serve(
  Map<String, _Place> places,
  String key,
  String ref,
  (String, String?)? vote,
) {
  final place = places.putIfAbsent(key, _Place.new);
  place.buses.add(ref);
  if (vote != null) place.towards.add(vote);
}

Json? _mostCommon(List<(String, String?)> votes) {
  if (votes.isEmpty) return null;
  final counts = <String, int>{};
  final ruFor = <String, String>{};
  for (final (uz, ru) in votes) {
    counts[uz] = (counts[uz] ?? 0) + 1;
    if (ru != null) ruFor[uz] = ru;
  }
  final best = counts.entries.reduce(
    (a, b) =>
        b.value > a.value || (b.value == a.value && b.key.compareTo(a.key) < 0)
        ? b
        : a,
  );
  return {'uz': best.key, 'ru': ruFor[best.key] ?? best.key};
}

/// How close a busless stop must be to a served one of the same name to be
/// the same stop mapped twice.
const doubleRadiusMetres = 250.0;

/// A `bus_stop` node no route uses, next to a served stop with the same
/// name, is that stop mapped twice (search showed it as a row with no
/// direction and no buses). Keep the served one.
void _dropDoubles(Map<String, Json> stops) {
  final served = [
    for (final s in stops.values)
      if ((s['buses']! as List).isNotEmpty) s,
  ];
  stops.removeWhere(
    (_, s) =>
        (s['buses']! as List).isEmpty &&
        served.any(
          (o) =>
              _uzName(o) == _uzName(s) &&
              _metres(o, s) <= doubleRadiusMetres,
        ),
  );
}

String _uzName(Json stop) => ((stop['name']! as Map)['uz']! as String)
    .toLowerCase();

/// Flat-earth distance: exact enough across a few hundred metres.
double _metres(Json a, Json b) {
  const metresPerDegree = 111320.0;
  final lat = (a['lat']! as num).toDouble();
  final dLat = (lat - (b['lat']! as num).toDouble()) * metresPerDegree;
  final dLng =
      ((a['lng']! as num).toDouble() - (b['lng']! as num).toDouble()) *
      metresPerDegree *
      math.cos(lat * math.pi / 180);
  return math.sqrt(dLat * dLat + dLng * dLng);
}

/// About 1 m: plenty for a stop, and a smaller file.
double _round(double v) => (v * 100000).round() / 100000;

/// "2" < "10" < "17T" < "51" (numbers by value, then the suffix).
int compareBusNumbers(String a, String b) {
  final ma = RegExp(r'^(\d+)(.*)$').firstMatch(a);
  final mb = RegExp(r'^(\d+)(.*)$').firstMatch(b);
  if (ma != null && mb != null) {
    final byNumber = int.parse(ma[1]!).compareTo(int.parse(mb[1]!));
    return byNumber != 0 ? byNumber : ma[2]!.compareTo(mb[2]!);
  }
  if (ma != null) return -1;
  if (mb != null) return 1;
  return a.compareTo(b);
}

/// `tool/stops/overrides.json`: hand fixes that survive a re-import.
/// `{"remove": [id], "set": {id: {field: value}}, "add": [stop]}`.
void _applyOverrides(Map<String, Json> stops, Json overrides) {
  for (final id in (overrides['remove'] as List? ?? const []).cast<String>()) {
    stops.remove(id);
  }
  final set = (overrides['set'] as Map? ?? const {}).cast<String, Object?>();
  for (final MapEntry(key: id, value: fields) in set.entries) {
    final stop = stops[id];
    if (stop == null) {
      throw ArgumentError('overrides.json sets $id, which is not in OSM');
    }
    stop.addAll((fields! as Map).cast<String, Object?>());
  }
  for (final stop in (overrides['add'] as List? ?? const []).cast<Json>()) {
    stops[stop['id']! as String] = stop;
  }
}

/// Cyrillic letters that look Latin, as mappers mix them in refs ("9Т").
const _lookalikes = {
  'А': 'A', 'В': 'B', 'Е': 'E', 'К': 'K', 'М': 'M', 'Н': 'H', 'О': 'O', //
  'Р': 'P', 'С': 'C', 'Т': 'T', 'Х': 'X', 'У': 'Y',
};

/// "9т" / "9Т" → "9T": one spelling per bus, in Latin capitals.
String normalizeBusRef(String ref) =>
    ref.trim().toUpperCase().split('').map((c) => _lookalikes[c] ?? c).join();

/// An Uzbek Latin name as the app shows it: [uzApostrophes], Cyrillic
/// look-alikes inside a Latin name ("Sergeli-6А" → "6A"), and words mappers
/// often type without ʻ ("kochasi" → "koʻchasi").
String uzLatin(String text) => _uzWords(_latinLookalikes(uzApostrophes(text)));

/// Lower-case look-alikes; [_lookalikes] has the capitals.
const _lowerLookalikes = {
  'а': 'a', 'е': 'e', 'о': 'o', 'р': 'p', 'с': 'c', 'х': 'x', 'у': 'y', //
};

/// Only when Latin letters outnumber Cyrillic ones: a Russian name with a
/// Latin brand in it ("Поворот на Food City") stays as it is.
String _latinLookalikes(String text) {
  final latin = RegExp('[A-Za-z]').allMatches(text).length;
  final cyrillic = RegExp('[Ѐ-ӿ]').allMatches(text).length;
  if (cyrillic == 0 || latin <= cyrillic) return text;
  return text
      .split('')
      .map((c) => _lookalikes[c] ?? _lowerLookalikes[c] ?? c)
      .join();
}

/// Whole words, first letter's case kept.
const _uzSpelling = {'kochasi': 'koʻchasi'};

String _uzWords(String text) => text.replaceAllMapped(
  RegExp(r'[A-Za-zʻʼ]+'),
  (m) {
    final word = m[0]!;
    final fixed = _uzSpelling[word.toLowerCase()];
    if (fixed == null) return word;
    return word[0] == word[0].toUpperCase()
        ? fixed[0].toUpperCase() + fixed.substring(1)
        : fixed;
  },
);

/// Uzbek Latin apostrophes as CLAUDE.md wants them: ʻ (U+02BB) after o and
/// g, ʼ (U+02BC) for the tutuq belgisi; mappers type ' ’ ‘ or `.
String uzApostrophes(String text) => text
    .replaceAllMapped(RegExp('([oOgG])[\'’‘`ʼ]'), (m) => '${m[1]}ʻ')
    .replaceAll(RegExp('[\'’`]'), 'ʼ');
