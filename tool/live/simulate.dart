// Sweeps the live-arrival parameters over a simulated line and prints one
// line per setting (docs/SPEC.md §10, Simulation):
//
//   dart run tool/live/simulate.dart [--days 200] [--seed 1]
//
// The chosen values go into LiveParams and SPEC §10 with the date.
import 'dart:io';

import 'package:vaqtida/domain/live/live_params.dart';

import 'sim.dart';

void main(List<String> args) {
  int arg(String name, int fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length
        ? int.tryParse(args[i + 1]) ?? fallback
        : fallback;
  }

  final days = arg('days', 200);
  final seed = arg('seed', 1);
  final sim = Simulator(const SimWorld(), seed: seed);
  final world = sim.days(days);
  stdout.writeln(
    '${world.length} days, ${world.first.arrivals.length} buses '
    'on the first, ${world.first.taps.length} taps',
  );

  void row(String label, LiveParams params) =>
      stdout.writeln('${label.padRight(28)} ${sim.run(world, params: params)}');

  row('defaults', const LiveParams());
  for (final tolPer in [0.15, 0.25, 0.35]) {
    row('tolPerMin $tolPer', LiveParams(tolPerMin: tolPer));
  }
  for (final sigmaPer in [0.15, 0.2, 0.3]) {
    row('sigmaPerMin $sigmaPer', LiveParams(sigmaPerMin: sigmaPer));
  }
  for (final base in [0.5, 1.0, 1.5]) {
    row('sigmaBaseMin $base', LiveParams(sigmaBaseMin: base));
  }
  for (final h in [0.05, 0.08, 0.12, 0.16]) {
    row('learnBandwidth $h', LiveParams(learnBandwidth: h));
  }
  for (final m in [40.0, 60.0, 100.0]) {
    row('learnMaxTakenMin $m', LiveParams(learnMaxTakenMin: m));
  }
  row('no learning', const LiveParams(minLearnPairs: 1 << 30));
}
