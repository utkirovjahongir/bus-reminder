import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';

import '../../tool/stops/osm_stops.dart';

Map<String, Object?> node(int id, Map<String, String> tags) => {
  'type': 'node',
  'id': id,
  'lat': 41.3 + id / 1000,
  'lon': 69.2 + id / 1000,
  'tags': tags,
};

Map<String, Object?> route(
  String ref,
  List<(String, int, String)> members, {
  String? to,
  String? toRu,
  String? duration,
  int? id,
}) => {
  'type': 'relation',
  'id': id ?? ref.hashCode,
  'tags': {
    'type': 'route',
    'route': 'bus',
    'ref': ref,
    'to': ?to,
    'to:ru': ?toRu,
    'duration': ?duration,
  },
  'members': [
    for (final (type, ref, role) in members)
      {'type': type, 'ref': ref, 'role': role},
  ],
};

final overpass = <String, Object?>{
  'elements': [
    node(1, {'public_transport': 'stop_position', 'name': 'Новза'}),
    node(2, {
      'public_transport': 'platform',
      'name:uz': 'Novza',
      'name:ru': 'Новза',
    }),
    node(3, {'public_transport': 'stop_position', 'name': "Yo'ldosh ko'chasi"}),
    {
      'type': 'way',
      'id': 5,
      'center': {'lat': 41.31, 'lon': 69.25},
      'tags': {'public_transport': 'platform', 'name': 'Chorsu'},
    },
    node(9, {'highway': 'bus_stop', 'name': 'Eski stop'}),
    node(10, {'public_transport': 'platform'}), // no name anywhere
    route(
      '51',
      [('node', 1, 'stop'), ('node', 2, 'platform'), ('node', 3, 'stop')],
      to: 'Chorsu',
      toRu: 'Чорсу',
    ),
    route('67', [('node', 1, 'stop')], to: 'Olmazor'),
    route('99', [('node', 10, 'platform')]),
    route('9Т', [('way', 5, 'platform')], to: 'Sergeli'),
  ],
};

Map<String, Map<String, Object?>> byId(Map<String, Object?> asset) => {
  for (final s in (asset['stops']! as List).cast<Map<String, Object?>>())
    s['id']! as String: s,
};

void main() {
  final asset = buildStops(overpass, dataVersion: 3, generatedAt: '2026-10-10');
  final stops = byId(asset);

  test('a stop and its platform become one stop: the platform', () {
    final novza = stops['osm:n2']!;
    expect(novza['name'], {'uz': 'Novza', 'ru': 'Новза'});
    expect(stops, isNot(contains('osm:n1')));
    // Route 67 lists only the stop position; it joins the same platform.
    expect(novza['buses'], ['51', '67']);
    // A tie between the two directions: the first by name, every time.
    expect(novza['towards'], {'uz': 'Chorsu', 'ru': 'Чорсу'});
  });

  test('a stop without a platform stays, named from its own tags', () {
    final yoldosh = stops['osm:n3']!;
    expect(yoldosh['name'], {
      'uz': 'Yoʻldosh koʻchasi',
      'ru': "Yo'ldosh ko'chasi",
    });
    expect(yoldosh['towards'], {'uz': 'Chorsu', 'ru': 'Чорсу'});
  });

  test('platform ways use their centre; refs are written in Latin', () {
    final chorsu = stops['osm:w5']!;
    expect((chorsu['lat'], chorsu['lng']), (41.31, 69.25));
    expect(chorsu['buses'], ['9T']);
  });

  test('a named bus stop no route uses is kept; unnamed ones are not', () {
    expect(stops['osm:n9']!['buses'], isEmpty);
    expect(stops, isNot(contains('osm:n10')));
  });

  test('the result is what the app reads', () {
    final parsed = StopsAsset.parse(jsonEncode(asset));
    expect(parsed.dataVersion, 3);
    expect(parsed.stops.map((s) => s.id), [
      'osm:n2',
      'osm:n3',
      'osm:n9',
      'osm:w5',
    ]);
    expect(asset['license'], contains('OpenStreetMap'));
  });

  test('overrides remove, fix and add, and survive a re-import', () {
    final fixed = byId(
      buildStops(
        overpass,
        dataVersion: 4,
        generatedAt: '2026-10-10',
        overrides: {
          'remove': ['osm:n9'],
          'set': {
            'osm:n3': {
              'name': {'uz': 'Yoʻldosh', 'ru': 'Йулдош'},
            },
          },
          'add': [
            {
              'id': 'manual:1',
              'name': {'uz': 'Yangi', 'ru': 'Новая'},
              'lat': 41.3,
              'lng': 69.2,
              'buses': ['51'],
            },
          ],
        },
      ),
    );
    expect(fixed, isNot(contains('osm:n9')));
    expect(fixed['osm:n3']!['name'], {'uz': 'Yoʻldosh', 'ru': 'Йулдош'});
    expect(fixed['manual:1']!['buses'], ['51']);
    expect(
      () => buildStops(
        overpass,
        dataVersion: 4,
        generatedAt: '',
        overrides: {
          'set': {'osm:n404': <String, Object?>{}},
        },
      ),
      throwsArgumentError,
    );
  });

  test('a busless stop beside a served one of the same name is dropped', () {
    Map<String, Object?> at(int id, double lat, double lng, String name) => {
      'type': 'node',
      'id': id,
      'lat': lat,
      'lon': lng,
      'tags': {'highway': 'bus_stop', 'name': name},
    };
    final result = byId(
      buildStops(
        {
          'elements': [
            at(1, 41.30000, 69.20000, 'Novza'),
            at(2, 41.30100, 69.20100, 'Novza'), // ~140 m away, no route
            at(3, 41.31000, 69.20000, 'Novza'), // ~1.1 km away
            at(4, 41.30010, 69.20010, 'Chilonzor'), // close, other name
            route('51', [('node', 1, 'platform')]),
          ],
        },
        dataVersion: 1,
        generatedAt: '',
      ),
    );
    expect(result.keys, unorderedEquals(['osm:n1', 'osm:n3', 'osm:n4']));
  });

  group('patterns', () {
    List<Map<String, Object?>> patternsOf(Map<String, Object?> asset) =>
        (asset['patterns']! as List).cast<Map<String, Object?>>();

    test('a route keeps its stops in order, with ends and metres', () {
      final patterns = patternsOf(asset);
      // 67, 99 and 9Т list fewer than two stops: no pattern.
      expect(patterns, hasLength(1));
      final p = patterns.single;
      expect(p['id'], 'osm:r${'51'.hashCode}');
      expect(p['ref'], '51');
      expect(p['stops'], ['osm:n2', 'osm:n3']);
      // No `from` tag: the first stop's name; `to` from the tags.
      expect(p['from'], {'uz': 'Novza', 'ru': 'Новза'});
      expect(p['to'], {'uz': 'Chorsu', 'ru': 'Чорсу'});
      // ~139 m in a straight line, × 1.3.
      expect((p['metres']! as List).single, inInclusiveRange(175, 190));
      expect(p, isNot(contains('durationMin')));
    });

    final lines = <String, Object?>{
      'elements': [
        node(1, {'public_transport': 'stop_position', 'name': 'A'}),
        node(2, {'public_transport': 'platform', 'name': 'A'}),
        node(3, {'public_transport': 'platform', 'name': 'B'}),
        node(4, {'public_transport': 'platform', 'name': 'C'}),
        route('5', [
          ('node', 1, 'stop'),
          ('node', 2, 'platform'),
          ('node', 3, 'platform'),
          ('node', 4, 'platform'),
        ], duration: '01:10'),
        // The same platform twice in a row counts once; a lone stop
        // position at the end joins the platform route 5 paired it with.
        route('6', [
          ('node', 3, 'platform'),
          ('node', 3, 'platform'),
          ('node', 1, 'stop'),
        ], id: 600),
      ],
    };

    test('lone stop positions, repeats and the trip duration', () {
      final patterns = patternsOf(
        buildStops(lines, dataVersion: 1, generatedAt: ''),
      );
      expect(patterns.map((p) => p['ref']), ['5', '6']);
      expect(patterns[0]['stops'], ['osm:n2', 'osm:n3', 'osm:n4']);
      expect(patterns[0]['durationMin'], 70);
      expect(patterns[1]['stops'], ['osm:n3', 'osm:n2']);
    });

    test('overrides remove patterns, and removed stops leave them', () {
      final patterns = patternsOf(
        buildStops(
          lines,
          dataVersion: 1,
          generatedAt: '',
          overrides: {
            'remove': ['osm:r600', 'osm:n3'],
          },
        ),
      );
      expect(patterns.single['stops'], ['osm:n2', 'osm:n4']);
    });

    test('the trip duration: MM, HH:MM, HH:MM:SS', () {
      expect(parseDurationMinutes('45'), 45);
      expect(parseDurationMinutes('01:10'), 70);
      expect(parseDurationMinutes('1:05:30'), 66);
      expect(parseDurationMinutes('0'), isNull);
      expect(parseDurationMinutes('about an hour'), isNull);
      expect(parseDurationMinutes(null), isNull);
    });

    test('lost stop ids: replaced by a same-named stop close by', () {
      Map<String, Object?> stop(String id, String name, double lat) => {
        'id': id,
        'name': {'uz': name, 'ru': name},
        'lat': lat,
        'lng': 69.2,
        'buses': ['51'],
      };
      final previous = {
        'stops': [
          stop('osm:n1', 'Novza', 41.3),
          stop('osm:n2', 'Chorsu', 41.31),
          stop('osm:n3', 'Olmazor', 41.32),
        ],
        'replacedIds': {'osm:n0': 'osm:n1'},
      };
      final (asset, lost) = withReplacedIds({
        'stops': [
          stop('osm:n9', 'Novza', 41.3002), // 22 m from n1
          stop('osm:n8', 'Chorsu', 41.312), // 220 m: too far
          stop('osm:n3', 'Olmazor', 41.32),
        ],
      }, previous);
      expect(asset['replacedIds'], {'osm:n0': 'osm:n9', 'osm:n1': 'osm:n9'});
      expect(lost.map((s) => s['id']), ['osm:n2']);
    });

    test('the coverage report counts directions and flags gaps', () {
      final report = patternCoverage(
        buildStops(lines, dataVersion: 1, generatedAt: ''),
        relations: 2,
      );
      expect(report, contains('route relations with a ref: 2, patterns: 2'));
      expect(report, contains('bus numbers: 2, in both directions: 0'));
      expect(report, contains('patterns with a duration: 1'));
    });
  });

  group('helpers', () {
    test('Uzbek Latin names: look-alikes and missing ʻ fixed', () {
      expect(uzLatin('Sergeli-6А dahasi'), 'Sergeli-6A dahasi');
      expect(uzLatin('Gulobod kochasi'), 'Gulobod koʻchasi');
      expect(uzLatin("Kochasi o'rtasi"), 'Koʻchasi oʻrtasi');
      // Russian with a Latin brand stays Russian.
      expect(uzLatin('Поворот на Food City'), 'Поворот на Food City');
      expect(uzLatin('Новза'), 'Новза');
    });

    test('bus numbers sort by number, then suffix', () {
      final refs = ['51', '9T', '17T', '2', '17', 'S1']
        ..sort(compareBusNumbers);
      expect(refs, ['2', '9T', '17', '17T', '51', 'S1']);
    });

    test('Cyrillic look-alikes in refs become Latin', () {
      expect(normalizeBusRef('9Т'), '9T');
      expect(normalizeBusRef(' 13т '), '13T');
      expect(normalizeBusRef('51'), '51');
    });

    test('Uzbek apostrophes: ʻ after o and g, ʼ elsewhere', () {
      expect(uzApostrophes("G'afur G'ulom"), 'Gʻafur Gʻulom');
      expect(uzApostrophes('ko’chasi'), 'koʻchasi');
      expect(uzApostrophes("ma'lumot"), 'maʼlumot');
      expect(uzApostrophes('Chorsu'), 'Chorsu');
    });
  });
}
