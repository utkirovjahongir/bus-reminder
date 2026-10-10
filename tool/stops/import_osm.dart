// Builds assets/stops_tashkent.json from OpenStreetMap (docs/PLAN.md,
// Phase 6). OSM data is under the ODbL: an open licence, not scraping. Never
// point this at Yandex, 2GIS or ATTO (CLAUDE.md).
//
//   dart run tool/stops/import_osm.dart --version 2
//   dart run tool/stops/import_osm.dart --version 2 --input saved.json
//
// Bump --version whenever the file changes: the app re-seeds only when it
// grows. Hand fixes go in tool/stops/overrides.json, so a re-import keeps them.
import 'dart:convert';
import 'dart:io';

import 'osm_stops.dart';

/// The Tashkent box used for the 2026-10-09 survey (docs/PLAN.md, Phase 6).
const _bbox = '41.18,69.10,41.43,69.45';
const _overpass = 'https://overpass-api.de/api/interpreter';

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

  final raw = input != null
      ? await File(input).readAsString()
      : await _download();
  final overridesFile = File('tool/stops/overrides.json');
  final overrides = overridesFile.existsSync()
      ? (jsonDecode(await overridesFile.readAsString()) as Map)
            .cast<String, Object?>()
      : const <String, Object?>{};

  final now = DateTime.now().toUtc();
  final asset = buildStops(
    (jsonDecode(raw) as Map).cast<String, Object?>(),
    dataVersion: version,
    generatedAt: now.toIso8601String().substring(0, 10),
    overrides: overrides,
  );
  await File(out).writeAsString(_format(asset));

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
}

Future<String> _download() async {
  final client = HttpClient()..userAgent = 'vaqtida-stops-import/1.0';
  try {
    final request = await client.postUrl(Uri.parse(_overpass));
    request.headers.contentType = ContentType(
      'application',
      'x-www-form-urlencoded',
    );
    request.write('data=${Uri.encodeQueryComponent(_query)}');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw HttpException('Overpass answered ${response.statusCode}: $body');
    }
    return body;
  } finally {
    client.close();
  }
}

/// One stop per line: small for the APK, readable in a diff.
String _format(Map<String, Object?> asset) {
  final stops = asset['stops']! as List;
  final head = {...asset}..remove('stops');
  final buffer = StringBuffer('{\n');
  for (final MapEntry(:key, :value) in head.entries) {
    buffer.writeln('  ${jsonEncode(key)}: ${jsonEncode(value)},');
  }
  buffer.writeln('  "stops": [');
  for (final (i, stop) in stops.indexed) {
    buffer.write('    ${jsonEncode(stop)}');
    buffer.writeln(i < stops.length - 1 ? ',' : '');
  }
  buffer.writeln('  ]');
  buffer.writeln('}');
  return buffer.toString();
}
