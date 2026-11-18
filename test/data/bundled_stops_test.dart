import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';

import '../support/test_services.dart';

/// The file that ships in the APK (tool/stops/import_osm.dart builds it).
void main() {
  final asset = StopsAsset.parse(
    File('assets/stops_tashkent.json').readAsStringSync(),
  );

  test('parses, with a data version the app will seed', () {
    expect(asset.dataVersion, greaterThan(0));
    expect(asset.stops.length, greaterThan(1000));
  });

  test('ids are unique and stable OSM ids', () {
    final ids = asset.stops.map((s) => s.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.where((id) => !id.startsWith('osm:')), isEmpty);
  });

  test('every stop is in Tashkent, named, with Latin bus numbers', () {
    for (final s in asset.stops) {
      expect(s.lat, inInclusiveRange(41.15, 41.45), reason: s.id);
      expect(s.lng, inInclusiveRange(69.05, 69.50), reason: s.id);
      expect(s.nameUz.trim(), isNotEmpty, reason: s.id);
      expect(s.nameRu.trim(), isNotEmpty, reason: s.id);
      for (final bus in s.buses) {
        expect(bus, matches(RegExp(r'^[0-9A-Z]+$')), reason: '${s.id} $bus');
      }
    }
  });

  test('Uzbek names use ʻ, not an ASCII apostrophe', () {
    final ascii = asset.stops.where(
      (s) => RegExp("[oOgG]'").hasMatch(s.nameUz),
    );
    expect(ascii.map((s) => s.id), isEmpty);
  });

  test('patterns: OSM relations, real stops, most served stops covered', () {
    expect(asset.patterns.length, greaterThan(50));
    final ids = asset.patterns.map((p) => p.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.where((id) => !id.startsWith('osm:r')), isEmpty);
    final inPattern = {for (final p in asset.patterns) ...p.stopIds};
    final served = asset.stops.where((s) => s.buses.isNotEmpty);
    final covered = served.where((s) => inPattern.contains(s.id)).length;
    expect(covered / served.length, greaterThan(0.95));
    for (final p in asset.patterns) {
      expect(p.ref, matches(RegExp(r'^[0-9A-Z]+$')), reason: p.id);
      // Every stop of a pattern lists the pattern's bus.
      for (final id in p.stopIds) {
        final stop = asset.stops.firstWhere((s) => s.id == id);
        expect(stop.buses, contains(p.ref), reason: '${p.id} at $id');
      }
    }
  });

  test('seeds into the database and is searchable', () async {
    final t = await TestServices.create(executor: NativeDatabase.memory());
    addTearDown(t.close);
    expect(await t.services.stops.seedIfNewer(asset), isTrue);
    expect(await t.services.stops.count(), asset.stops.length);
    expect(await t.services.stops.search('chorsu'), isNotEmpty);
    expect(await t.services.patterns.count(), asset.patterns.length);
  });
}
