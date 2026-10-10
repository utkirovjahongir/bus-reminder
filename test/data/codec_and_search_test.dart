import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/data/mappers.dart';
import 'package:vaqtida/data/stops/stop_search.dart';
import 'package:vaqtida/data/stops/stops_asset.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/time/local_date.dart';

void main() {
  group('recurrence column', () {
    test('every kind round-trips', () {
      for (final r in [
        const Daily(),
        const Weekdays(),
        Custom({5, 1, 3}),
        Custom({}),
        Once(LocalDate(2026, 10, 14)),
      ]) {
        expect(RecurrenceCodec.decode(RecurrenceCodec.encode(r)), r);
      }
    });

    test('the stored text is stable (changing it needs a migration)', () {
      expect(RecurrenceCodec.encode(const Daily()), 'daily');
      expect(RecurrenceCodec.encode(const Weekdays()), 'weekdays');
      expect(RecurrenceCodec.encode(Custom({5, 1, 3})), 'custom:1,3,5');
      expect(
        RecurrenceCodec.encode(Once(LocalDate(2026, 10, 14))),
        'once:2026-10-14',
      );
    });

    test('anything else is a FormatException', () {
      for (final bad in ['', 'monthly', 'daily:1', 'once:', 'custom:x']) {
        expect(
          () => RecurrenceCodec.decode(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });
  });

  group('stop search folding', () {
    test('Latin, Cyrillic and apostrophes fold to the same words', () {
      for (final typed in ['Novza', 'novza', 'НОВЗА', 'новза']) {
        expect(StopSearch.words(typed), ['novza'], reason: typed);
      }
      for (final typed in ['Yoʻnalish', "Yo'nalish", 'Yo’nalish', 'yonalish']) {
        expect(StopSearch.words(typed), ['yonalish'], reason: typed);
      }
      expect(StopSearch.words('Ғафур Ғулом'), ['gafur', 'gulom']);
      expect(StopSearch.words('Chilonzor-5 (bozor)'), [
        'chilonzor',
        '5',
        'bozor',
      ]);
      expect(StopSearch.words('  ,. '), isEmpty);
    });

    test('the key has every word of both names once, space-delimited', () {
      expect(StopSearch.key(['Gʻafur Gʻulom', 'Гафур Гулом']), ' gafur gulom ');
      expect(StopSearch.key(['Novza', 'Новза']), ' novza ');
    });
  });

  group('stops asset', () {
    test('reads the SPEC shape', () {
      final asset = StopsAsset.parse('''
        {"dataVersion": 3, "stops": [{
          "id": "osm:n1", "name": {"uz": "Novza", "ru": "Новза"},
          "towards": {"uz": "Chorsu", "ru": "Чорсу"},
          "lat": 41.29, "lng": 69.22, "buses": ["51", 67]
        }]}
      ''');
      expect(asset.dataVersion, 3);
      final stop = asset.stops.single;
      expect(stop.name('ru'), 'Новза');
      expect(stop.towards('uz'), 'Chorsu');
      expect(stop.buses, ['51', '67']);
      expect((stop.lat, stop.lng), (41.29, 69.22));
    });

    test('the bundled file parses', () {
      final asset = StopsAsset.parse(
        '{"dataVersion": 0, "license": "ODbL", "stops": []}',
      );
      expect(asset.stops, isEmpty);
    });

    test('a bad shape fails loudly', () {
      for (final bad in [
        '[]',
        '{"stops": []}',
        '{"dataVersion": 1, "stops": [{"id": "x"}]}',
        '{"dataVersion": 1, "stops": [{"id": "x", "name": {"uz": "A"}, '
            '"lat": 1, "lng": 2, "buses": []}]}',
      ]) {
        expect(() => StopsAsset.parse(bad), throwsFormatException, reason: bad);
      }
    });
  });
}
