/// Turns an Overpass answer (bus routes of Tashkent, their member nodes,
/// platform ways with centres, named bus_stop nodes) into the stops asset of
/// docs/SPEC.md §7. Plain Dart: `tool/stops/import_osm.dart` runs it, the
/// tests feed it small hand-made answers.
library;

import 'dart:math' as math;

import 'package:vaqtida/domain/model/bus_ref.dart';

export 'package:vaqtida/domain/model/bus_ref.dart';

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
  // platform (where people stand), and remembers the pair. Each route's
  // calls are kept in order for its pattern (docs/SPEC.md §7, Route
  // patterns); a lone stop position is resolved after pass 2.
  final places = <String, _Place>{};
  final stopToPlatform = <String, String>{};
  final platformToStop = <String, String>{};
  final stopOnly = <(String, String, (String, String?)?)>[];
  final calls = <Json, List<(String, bool)>>{};
  for (final route in routes) {
    final tags = route['tags'] as Map<String, String>;
    final ref = normalizeBusRef(tags['ref']!);
    final toUzRaw = tags['to:uz'] ?? tags['to'];
    final toUz = toUzRaw == null ? null : uzLatin(toUzRaw);
    final vote = toUz == null ? null : (toUz, tags['to:ru']);
    final members = ((route['members'] as List?) ?? const []).cast<Json>();
    final sequence = calls[route] = [];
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
          sequence.add((nextKey, false));
          i++; // the platform is handled
        } else {
          stopOnly.add((key, ref, vote));
          sequence.add((key, true));
        }
      } else if (_platformRoles.contains(role)) {
        _serve(places, key, ref, vote);
        sequence.add((key, false));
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
  final removed = {
    for (final id in (overrides['remove'] as List? ?? const []).cast<String>())
      id,
  };
  final patterns = <Json>[
    for (final MapEntry(key: route, value: sequence) in calls.entries)
      if (!removed.contains('osm:r${route['id']}'))
        ?_pattern(route, [
          for (final (key, lone) in sequence)
            'osm:${lone ? stopToPlatform[key] ?? key : key}',
        ], stops),
  ]..sort(_comparePatterns);
  final sorted = stops.keys.toList()..sort();
  return {
    'dataVersion': dataVersion,
    'generatedAt': generatedAt,
    'license': 'ODbL-1.0, © OpenStreetMap contributors',
    'stops': [for (final id in sorted) stops[id]],
    'patterns': patterns,
  };
}

/// Straight lines are shorter than roads; this stretches them.
const detourFactor = 1.3;

/// One route relation as a pattern: its stops in order, only those in the
/// stops list, a stop repeated next to itself once. Null with fewer than 2.
Json? _pattern(Json route, List<String> ids, Map<String, Json> stops) {
  final order = <String>[];
  for (final id in ids) {
    if (!stops.containsKey(id)) continue;
    if (order.isNotEmpty && order.last == id) continue;
    order.add(id);
  }
  if (order.length < 2) return null;
  final tags = route['tags'] as Map<String, String>;
  Json end(String side, Json stop) {
    final raw = tags['$side:uz'] ?? tags[side];
    final name = stop['name']! as Map;
    return {
      'uz': raw == null ? name['uz'] : uzLatin(raw.trim()),
      'ru': (tags['$side:ru'] ?? tags[side])?.trim() ?? name['ru'],
    };
  }

  final duration = parseDurationMinutes(tags['duration']);
  return {
    'id': 'osm:r${route['id']}',
    'ref': normalizeBusRef(tags['ref']!),
    'from': end('from', stops[order.first]!),
    'to': end('to', stops[order.last]!),
    'stops': order,
    'metres': [
      for (var k = 0; k + 1 < order.length; k++)
        (_metres(stops[order[k]]!, stops[order[k + 1]]!) * detourFactor)
            .round(),
    ],
    'durationMin': ?duration,
  };
}

int _comparePatterns(Json a, Json b) {
  final byRef = compareBusNumbers(a['ref']! as String, b['ref']! as String);
  return byRef != 0 ? byRef : (a['id']! as String).compareTo(b['id']! as String);
}

/// OSM's `duration`: `MM`, `HH:MM` or `HH:MM:SS`, in whole minutes; null
/// for anything else.
int? parseDurationMinutes(String? raw) {
  final m = RegExp(r'^\s*(\d+)(?::(\d{1,2}))?(?::(\d{1,2}))?\s*$')
      .firstMatch(raw ?? '');
  if (m == null) return null;
  final parts = [m[1], m[2], m[3]].whereType<String>().map(int.parse).toList();
  final minutes = switch (parts) {
    [final mm] => mm.toDouble(),
    [final hh, final mm] => hh * 60.0 + mm,
    [final hh, final mm, final ss] => hh * 60.0 + mm + ss / 60,
    _ => null,
  };
  return minutes == null || minutes <= 0 ? null : minutes.round();
}

/// How close a new stop must be to a lost one, with the same Uzbek name, to
/// be its replacement (docs/SPEC.md §7, Replaced ids).
const replacedRadiusMetres = 60.0;

/// [asset] with `replacedIds`: every stop id of [previous] that is gone,
/// mapped to a new stop of the same Uzbek name within
/// [replacedRadiusMetres], plus [previous]'s own pairs carried forward.
/// Also returns the lost ids nothing replaced, for the import's report.
(Json, List<Json>) withReplacedIds(Json asset, Json? previous) {
  final now = {
    for (final s in (asset['stops']! as List).cast<Json>())
      s['id']! as String: s,
  };
  final replaced = <String, String>{};
  final lost = <Json>[];
  final oldStops = (previous?['stops'] as List? ?? const []).cast<Json>();
  for (final old in oldStops) {
    final id = old['id']! as String;
    if (now.containsKey(id)) continue;
    Json? best;
    var bestMetres = double.infinity;
    for (final s in now.values) {
      if (_uzName(s) != _uzName(old)) continue;
      final d = _metres(s, old);
      if (d <= replacedRadiusMetres && d < bestMetres) (best, bestMetres) = (s, d);
    }
    if (best == null) {
      lost.add(old);
    } else {
      replaced[id] = best['id']! as String;
    }
  }
  final carried = (previous?['replacedIds'] as Map? ?? const {})
      .cast<String, String>();
  for (final MapEntry(key: from, value: to) in carried.entries) {
    if (now.containsKey(from)) continue; // the id came back
    final target = now.containsKey(to) ? to : replaced[to];
    if (target != null) replaced.putIfAbsent(from, () => target);
  }
  final keys = replaced.keys.toList()..sort();
  return ({...asset, 'replacedIds': {for (final k in keys) k: replaced[k]}}, lost);
}

/// What the import found, one line per fact (docs/PLAN.md Phase 8).
List<String> patternCoverage(Json asset, {int relations = 0}) {
  final stops = (asset['stops']! as List).cast<Json>();
  final patterns = (asset['patterns'] as List? ?? const []).cast<Json>();
  final towards = <String, Set<String>>{};
  final inPattern = <String>{};
  final suspects = <String>[];
  for (final p in patterns) {
    final ref = p['ref']! as String;
    towards.putIfAbsent(ref, () => {}).add((p['to']! as Map)['uz'] as String);
    final ids = (p['stops']! as List).cast<String>();
    inPattern.addAll(ids);
    final metres = (p['metres']! as List).cast<int>();
    final longest =
        metres.fold<int>(0, (a, b) => a > b ? a : b) / detourFactor;
    final loop = ids.toSet().length < ids.length;
    if (longest > 2500 || loop) {
      suspects.add(
        '${p['id']} ($ref): ${[if (longest > 2500) 'a ${(longest / 1000).toStringAsFixed(1)} km gap', if (loop) 'a stop called twice'].join(', ')}',
      );
    }
  }
  final oneWay = [
    for (final e in towards.entries)
      if (e.value.length < 2) e.key,
  ]..sort(compareBusNumbers);
  final served = stops.where((s) => (s['buses']! as List).isNotEmpty);
  return [
    'route relations with a ref: $relations, patterns: ${patterns.length}',
    'bus numbers: ${towards.length}, in both directions: '
        '${towards.length - oneWay.length}',
    if (oneWay.isNotEmpty) 'one direction only: ${oneWay.join(', ')}',
    'patterns with 8+ stops: '
        '${patterns.where((p) => (p['stops']! as List).length >= 8).length}',
    'patterns with a duration: '
        '${patterns.where((p) => p['durationMin'] != null).length}',
    'served stops in no pattern: '
        '${served.where((s) => !inPattern.contains(s['id'])).length}',
    'stops with no buses: ${stops.length - served.length}',
    if (suspects.isNotEmpty) 'check by hand:',
    for (final s in suspects) '  $s',
  ];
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

/// Cyrillic capitals that look Latin, for names; bus refs use
/// [normalizeBusRef].
const _lookalikes = {
  'А': 'A', 'В': 'B', 'Е': 'E', 'К': 'K', 'М': 'M', 'Н': 'H', 'О': 'O', //
  'Р': 'P', 'С': 'C', 'Т': 'T', 'Х': 'X', 'У': 'Y',
};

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
