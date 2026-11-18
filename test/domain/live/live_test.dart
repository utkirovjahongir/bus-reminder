import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/live/chains.dart';
import 'package:vaqtida/domain/live/crowd_feed.dart';
import 'package:vaqtida/domain/live/factor_learner.dart';
import 'package:vaqtida/domain/live/live_estimate.dart';
import 'package:vaqtida/domain/live/live_estimator.dart';
import 'package:vaqtida/domain/live/live_params.dart';
import 'package:vaqtida/domain/live/time_bin.dart';
import 'package:vaqtida/domain/live/travel_model.dart';
import 'package:vaqtida/domain/model/route_pattern.dart';
import 'package:vaqtida/domain/time/local_date.dart';
import 'package:vaqtida/domain/time/tashkent.dart';

/// Wednesday 2026-11-18, Tashkent time.
DateTime at(int hour, int minute, {int day = 18, int second = 0}) =>
    Tashkent.at(
      LocalDate(2026, 11, day),
      hour * 60 + minute,
    ).add(Duration(seconds: second));

/// 11 stops, 850 m apart: 3 min each at midday's 17 km/h.
final line = RoutePattern(
  id: 'p',
  ref: '87',
  fromUz: 'A',
  fromRu: 'A',
  toUz: 'K',
  toRu: 'K',
  stopIds: [for (var i = 0; i <= 10; i++) 's$i'],
  segmentMetres: List.filled(10, 850),
);

Sighting seen(int index, DateTime when, [double weight = 1]) =>
    Sighting(patternId: 'p', index: index, at: when, weight: weight);

void main() {
  const params = LiveParams();
  const model = TravelModel(params);

  group('time bins', () {
    test('edges, in Tashkent time', () {
      expect(binAt(at(6, 59)).period, DayPeriod.early);
      expect(binAt(at(7, 0)).period, DayPeriod.morningPeak);
      expect(binAt(at(12, 0)).period, DayPeriod.midday);
      expect(binAt(at(19, 59)).period, DayPeriod.eveningPeak);
      expect(binAt(at(23, 59)).period, DayPeriod.late);
      expect(binAt(at(0, 30)).period, DayPeriod.late);
      expect(binAt(at(12, 0)).day, DayType.weekday);
      // Friday 19:30 UTC is Saturday 00:30 in Tashkent.
      expect(binAt(DateTime.utc(2026, 11, 20, 19, 30)).day, DayType.weekend);
    });
  });

  group('travel model', () {
    test('metres over the time of day\'s speed, times the factor', () {
      expect(model.minutes(line, 0, 1, at(12, 0)), closeTo(3.0, 0.01));
      expect(model.minutes(line, 2, 2, at(12, 0)), 0);
      final slow = model.withFactors({('p', binAt(at(12, 0))): 1.5});
      expect(slow.minutes(line, 0, 2, at(12, 0)), closeTo(9.0, 0.01));
      // 13 km/h in the peak.
      expect(model.minutes(line, 0, 1, at(8, 0)), closeTo(3.92, 0.01));
    });

    test('a bus slows down when the peak starts on its way', () {
      // Leaves at 06:55: two segments at 20 km/h start before 07:00
      // (2.55 min each), the next two at the peak's 13 km/h.
      final t = model.minutes(line, 0, 4, at(6, 55));
      expect(t, closeTo(2 * 850 / (20000 / 60) + 2 * 850 / (13000 / 60), 0.01));
    });

    test('a pattern with a trip duration runs at its own speed', () {
      final own = RoutePattern(
        id: 'q',
        ref: '1',
        fromUz: 'A',
        fromRu: 'A',
        toUz: 'B',
        toRu: 'B',
        stopIds: const ['a', 'b'],
        segmentMetres: const [10000],
        durationMin: 40, // 15 km/h
      );
      expect(model.minutes(own, 0, 1, at(12, 0)), closeTo(40, 0.01));
      expect(model.minutes(own, 0, 1, at(8, 0)), closeTo(40 * 17 / 13, 0.01));
    });
  });

  group('chains', () {
    test('taps at one stop within 3 minutes are one sighting', () {
      final merged = mergeDuplicates([
        seen(3, at(8, 0)),
        seen(3, at(8, 2), 0.6),
        seen(3, at(8, 10)),
      ], params);
      expect(merged, hasLength(2));
      expect(merged.first.weight, closeTo(1.6, 1e-9));
      expect(merged.first.at, at(8, 0, second: 45)); // weighted mean
    });

    test('one bus joins up; buses 10 minutes apart stay apart', () {
      // 3 min per stop at midday.
      final chains = buildChains(line, [
        seen(0, at(12, 0)),
        seen(0, at(12, 10)),
        seen(2, at(12, 6, second: 30)), // the 12:00 bus, a bit late
        seen(2, at(12, 16)), // the 12:10 bus
        seen(1, at(12, 20)), // behind both: a third bus
      ], model);
      expect([for (final c in chains) c.sightings.length], [2, 2, 1]);
      expect(chains.first.last.index, 2);
    });

    test('order of input does not matter', () {
      final taps = [
        seen(0, at(12, 0)),
        seen(4, at(12, 12)),
        seen(2, at(12, 6)),
        seen(7, at(12, 21)),
      ];
      List<List<int>> shape(List<Chain> c) => [
        for (final x in c) [for (final s in x.sightings) s.index],
      ];
      expect(
        shape(buildChains(line, taps, model)),
        shape(buildChains(line, taps.reversed.toList(), model)),
      );
      expect(shape(buildChains(line, taps, model)), [
        [0, 2, 4, 7],
      ]);
    });
  });

  group('learning', () {
    /// Buses every 12 minutes for [days] days, each seen at stops 1 and 6,
    /// [ratio] times slower than the prior at midday.
    List<Sighting> history(double ratio, {int days = 5}) => [
      for (var d = 0; d < days; d++)
        for (var bus = 0; bus < 12; bus++)
          for (final stop in [1, 6])
            seen(
              stop,
              at(
                10,
                bus * 12,
                day: 9 + d,
              ).add(Duration(seconds: (stop * 3 * ratio * 60).round())),
            ),
    ];

    test('finds how much slower the line runs', () {
      final f = learnFactors(line, history(1.5), params);
      expect(f[('p', binAt(at(12, 0)))], closeTo(1.5, 0.05));
      expect(
        learnFactors(line, history(0.8), params)[('p', binAt(at(12, 0)))],
        closeTo(0.8, 0.05),
      );
    });

    test('too few pairs teach nothing', () {
      expect(learnFactors(line, history(1.5).take(6).toList(), params), {});
    });
  });

  group('estimates', () {
    const estimator = LiveEstimator();

    test('live: a bus seen upstream, combined from its sightings', () {
      final now = at(12, 8);
      final out = estimator.upcoming(
        pattern: line,
        stopIndex: 8,
        sightings: [seen(1, at(12, 0)), seen(3, at(12, 6))],
        now: now,
        factors: const {},
      );
      final e = out.single;
      expect(e.kind, EstimateKind.live);
      // From stop 3 at 12:06, 5 stops of 3 minutes: 12:21.
      expect(e.busAt!.difference(at(12, 21)).inSeconds.abs(), lessThan(60));
      expect(e.sigmaMin, greaterThanOrEqualTo(1));
      expect(e.confidence, Confidence.high);
      expect(e.sightingCount, 2);
    });

    test('a bus seen at or past the stop has passed', () {
      final out = estimator.upcoming(
        pattern: line,
        stopIndex: 4,
        sightings: [seen(1, at(12, 0)), seen(5, at(12, 12))],
        now: at(12, 13),
        factors: const {},
      );
      expect(out.where((e) => e.kind == EstimateKind.live), isEmpty);
    });

    test('a chain older than an hour is dropped', () {
      final out = estimator.upcoming(
        pattern: line,
        stopIndex: 10,
        sightings: [seen(0, at(11, 0))],
        now: at(12, 5),
        factors: const {},
      );
      expect(out.where((e) => e.kind == EstimateKind.live), isEmpty);
    });

    test('usually: the same time on three earlier weekdays', () {
      final sightings = [
        for (final day in [11, 12, 13]) seen(5, at(12, 30, day: day)),
      ];
      final out = estimator.upcoming(
        pattern: line,
        stopIndex: 5,
        sightings: sightings,
        now: at(12, 0),
        factors: const {},
      );
      expect(out.single.kind, EstimateKind.usually);
      expect(out.single.busAt, at(12, 30));
      // Two days are not a habit.
      expect(
        estimator
            .upcoming(
              pattern: line,
              stopIndex: 5,
              sightings: sightings.skip(1).toList(),
              now: at(12, 0),
              factors: const {},
            )
            .where((e) => e.kind == EstimateKind.usually),
        isEmpty,
      );
    });

    test('headway: the last pass plus the interval, then the entered time', () {
      final out = estimator.upcoming(
        pattern: line,
        stopIndex: 5,
        sightings: [seen(5, at(12, 0))],
        now: at(12, 6),
        factors: const {},
        intervalMin: 10,
      );
      expect(out.single.kind, EstimateKind.headway);
      expect(out.single.busAt, at(12, 10));
      expect(out.single.sigmaMin, 5);

      // No pass seen: the user's own time, with the interval kept.
      final entered = estimator.upcoming(
        pattern: line,
        stopIndex: 5,
        sightings: const [],
        now: at(12, 6),
        factors: const {},
        intervalMin: 10,
        enteredBusAt: at(12, 20),
      );
      expect(entered.single.kind, EstimateKind.entered);
      expect(entered.single.headwayMin, 10);
      expect(
        estimator.upcoming(
          pattern: line,
          stopIndex: 5,
          sightings: const [],
          now: at(12, 6),
          factors: const {},
        ),
        isEmpty,
      );
    });
  });

  group('leave advice', () {
    test('ETA − k·σ − walk − buffer; the SPEC example', () {
      final advice = leaveAdvice(
        [LiveEstimate(kind: EstimateKind.live, busAt: at(8, 20), sigmaMin: 2)],
        walkMin: 7,
        bufferMin: 2,
        now: at(8, 0),
        headwayMin: 15,
      )!;
      expect(advice.leaveAt, at(8, 9));
    });

    test('a frequent bus: half the margin; too late: the next bus', () {
      final buses = [
        LiveEstimate(kind: EstimateKind.live, busAt: at(8, 10), sigmaMin: 2),
        LiveEstimate(kind: EstimateKind.live, busAt: at(8, 18), sigmaMin: 2),
      ];
      final advice = leaveAdvice(
        buses,
        walkMin: 7,
        bufferMin: 2,
        now: at(8, 3),
        headwayMin: 8,
      )!;
      // 08:10 needs leaving at 08:00: gone. 08:18 − 1 − 9 = 08:08.
      expect(advice.estimate, buses[1]);
      expect(advice.leaveAt, at(8, 8));
    });
  });

  test('a shared sighting finds its stop in the pattern', () {
    final s = CrowdSighting(
      patternId: 'p',
      stopId: 's4',
      dataVersion: 3,
      at: at(8, 0),
    ).on(line)!;
    expect((s.index, s.weight), (4, Sighting.unknownWeight));
    expect(
      CrowdSighting(
        patternId: 'p',
        stopId: 'nowhere',
        dataVersion: 3,
        at: at(8, 0),
      ).on(line),
      isNull,
    );
  });
}
