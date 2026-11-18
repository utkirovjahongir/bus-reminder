import 'package:flutter_test/flutter_test.dart';

import '../../../tool/live/sim.dart';

/// The evidence for the live formula (docs/SPEC.md §10, Simulation): on a
/// made-up line with noisy buses and few, sometimes wrong taps, the
/// estimates must be calibrated and better than knowing the headway.
void main() {
  test('200 simulated weekdays meet the SPEC targets', () {
    final sim = Simulator(const SimWorld(), seed: 1);
    final result = sim.run(sim.days(200));
    // ignore: avoid_print
    print(result);
    expect(result.live, greaterThan(result.queries ~/ 3));
    expect(result.withinSigmaShare, greaterThanOrEqualTo(0.65));
    expect(result.withinTwoSigmaShare, greaterThanOrEqualTo(0.92));
    expect(result.phantomShare, lessThanOrEqualTo(0.05));
    expect(result.nearMae, lessThan(result.headwayMae));
  });
}
