// Builds assets/stops_tashkent.json from OpenStreetMap (docs/PLAN.md,
// Phase 6). OSM data is under the ODbL: an open licence, not scraping. Never
// point this at Yandex, 2GIS or ATTO (CLAUDE.md).
//
//   dart run tool/stops/import_osm.dart --version 3 --save
//   dart run tool/stops/import_osm.dart --version 3 --input tool/stops/cache/overpass-2026-11-17.json
//
// Bump --version whenever the file changes: the app re-seeds only when it
// grows. Hand fixes go in tool/stops/overrides.json, so a re-import keeps them.
// --save keeps the raw Overpass answer in tool/stops/cache/ (git-ignored), so
// the same OSM data can be rebuilt with --input. The current asset is read
// first: stop ids that disappear are listed, and those with a same-named stop
// close by go into `replacedIds` (docs/SPEC.md §7).
import 'dart:convert';
import 'dart:io';

import 'osm_stops.dart';

/// The Tashkent box used for the 2026-10-09 survey (docs/PLAN.md, Phase 6).
const _bbox = '41.18,69.10,41.43,69.45';

/// Public Overpass servers, tried in turn: the main one is often full.
const _servers = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
  'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
];

const _query =
    '[out:json][timeout:180][bbox:$_bbox];'
    'rel["type"="route"]["route"="bus"]->.r;.r out body;'
    'node(r.r);out body;'
    'way(r.r:"platform");out tags center;'
    'way(r.r:"platform_entry_only");out tags center;'
    'way(r.r:"platform_exit_only");out tags center;'
    'node["highway"="bus_stop"];out body;';

Future<void> main(List<String> args) async {
  String? arg(String name) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final version = int.tryParse(arg('version') ?? '');
  if (version == null) {
    stderr.writeln('Usage: import_osm.dart --version N [--input file]');
    exit(64);
  }
  final input = arg('input');
  final out = arg('out') ?? 'assets/stops_tashkent.json';
  final now = DateTime.now().toUtc();
  final today = now.toIso8601String().substring(0, 10);

  final raw = input != null
      ? await File(input).readAsString()
      : await _download();
  if (args.contains('--save') && input == null) {
    final cache = File('tool/stops/cache/overpass-$today.json');
    await cache.parent.create(recursive: true);
    await cache.writeAsString(raw);
    stdout.writeln('saved the Overpass answer to ${cache.path}');
  }
  final overridesFile = File('tool/stops/overrides.json');
  final overrides = overridesFile.existsSync()
      ? (jsonDecode(await overridesFile.readAsString()) as Map)
            .cast<String, Object?>()
      : const <String, Object?>{};
  final outFile = File(out);
  final previous = outFile.existsSync()
      ? (jsonDecode(await outFile.readAsString()) as Map)
            .cast<String, Object?>()
      : null;

  final overpass = (jsonDecode(raw) as Map).cast<String, Object?>();
  final (asset, lost) = withReplacedIds(
    buildStops(
      overpass,
      dataVersion: version,
      generatedAt: today,
      overrides: overrides,
    ),
    previous,
  );
  await outFile.writeAsString(_format(asset));

  final stops = asset['stops']! as List;
  final withBuses = stops.where(
    (s) => ((s as Map)['buses'] as List).isNotEmpty,
  );
  final buses = {
    for (final s in stops) ...((s as Map)['buses'] as List).cast<String>(),
  };
  stdout.writeln(
    '$out: ${stops.length} stops, ${withBuses.length} with buses, '
    '${buses.length} bus numbers (dataVersion $version)',
  );
  final relations = (overpass['elements']! as List)
      .cast<Map<String, Object?>>()
      .where(
        (e) =>
            e['type'] == 'relation' &&
            (e['tags'] as Map<String, Object?>?)?['ref'] != null,
      )
      .length;
  patternCoverage(asset, relations: relations).forEach(stdout.writeln);
  final replaced = (asset['replacedIds']! as Map).length;
  stdout.writeln('replaced stop ids (carried and new): $replaced');
  if (lost.isNotEmpty) {
    stdout.writeln(
      '${lost.length} stop ids are gone with nothing in their place; '
      'check them against the pilot users\' routes:',
    );
    for (final s in lost) {
      stdout.writeln('  ${s['id']} ${(s['name']! as Map)['uz']}');
    }
  }
}

Future<String> _download() async {
  final failures = <String>[];
  for (final server in _servers) {
    final client = HttpClient()..userAgent = 'vaqtida-stops-import/1.0';
    try {
      final request = await client.postUrl(Uri.parse(server));
      request.headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
      );
      request.write('data=${Uri.encodeQueryComponent(_query)}');
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode == 200 && body.trimLeft().startsWith('{')) {
        stdout.writeln('downloaded from $server');
        return body;
      }
      failures.add('$server: ${response.statusCode}');
    } on IOException catch (e) {
      failures.add('$server: $e');
    } finally {
      client.close();
    }
  }
  throw HttpException('No Overpass server answered:\n${failures.join('\n')}');
}

/// One stop or pattern per line: small for the APK, readable in a diff.
String _format(Map<String, Object?> asset) {
  final head = {...asset}
    ..remove('stops')
    ..remove('patterns');
  final buffer = StringBuffer('{\n');
  for (final MapEntry(:key, :value) in head.entries) {
    buffer.writeln('  ${jsonEncode(key)}: ${jsonEncode(value)},');
  }
  void list(String key, List<Object?> items, {required bool last}) {
    buffer.writeln('  "$key": [');
    for (final (i, item) in items.indexed) {
      buffer.write('    ${jsonEncode(item)}');
      buffer.writeln(i < items.length - 1 ? ',' : '');
    }
    buffer.writeln(last ? '  ]' : '  ],');
  }

  list('stops', asset['stops']! as List, last: false);
  list('patterns', asset['patterns']! as List, last: true);
  buffer.writeln('}');
  return buffer.toString();
}
