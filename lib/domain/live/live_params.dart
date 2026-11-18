/// Every number of the live-arrival formula (docs/SPEC.md §10) in one
/// place, so the simulation (tool/live) can sweep them and the SPEC can say
/// which were chosen. Times are minutes, speeds km/h.
final class LiveParams {
  const LiveParams({
    this.peakKmh = 13,
    this.middayKmh = 17,
    this.offPeakKmh = 20,
    this.minPatternKmh = 6,
    this.maxPatternKmh = 40,
    this.windowMin = 90,
    this.duplicateMin = 3,
    this.tolBaseMin = 2,
    this.tolPerMin = 0.25,
    this.maxLinkMin = 40,
    this.maxAgeMin = 60,
    this.sigmaBaseMin = 1,
    this.sigmaPerMin = 0.2,
    this.passedGraceMin = 1,
    this.highWeight = 1.6,
    this.mediumWeight = 1.0,
    this.highMaxAgeMin = 20,
    this.learnBandwidth = 0.12,
    this.minLearnPairs = 8,
    this.learnMaxTakenMin = 60,
    this.minFactor = 0.5,
    this.maxFactor = 2.5,
    this.minLearnMin = 6,
    this.historyDays = 28,
    this.usualMinDays = 3,
    this.usualClusterMin = 5,
    this.usualMaxProjectMin = 30,
    this.minGapMin = 4,
    this.minGaps = 10,
    this.kLongHeadway = 1.0,
    this.kShortHeadway = 0.5,
    this.longHeadwayMin = 12,
    this.shortHeadwayMin = 8,
  });

  /// Prior speeds by time of day, used when a pattern has no trip duration
  /// (and to shape one that has: peak and off-peak relative to midday).
  final double peakKmh;
  final double middayKmh;
  final double offPeakKmh;

  /// A pattern's own speed (metres ÷ OSM `duration`) outside this range is
  /// a mapping error and ignored.
  final double minPatternKmh;
  final double maxPatternKmh;

  /// Sightings older than this take no part in live chains.
  final double windowMin;

  /// Taps at one stop this close together are one sighting.
  final double duplicateMin;

  /// A sighting joins a chain when it is within tolBase + tolPer·T of
  /// where the chain's bus should be.
  final double tolBaseMin;
  final double tolPerMin;

  /// No chain link longer than this travel time: two buses could merge.
  final double maxLinkMin;

  /// A chain whose newest sighting is older than this is dropped.
  final double maxAgeMin;

  /// σ of one sighting's prediction: sigmaBase + sigmaPer·T.
  final double sigmaBaseMin;
  final double sigmaPerMin;

  /// A bus predicted this long ago may still be coming.
  final double passedGraceMin;

  /// Confidence: high from this chain weight (and young), medium from the
  /// other.
  final double highWeight;
  final double mediumWeight;
  final double highMaxAgeMin;

  /// Learning the per-pattern speed factor: the kernel width over
  /// log ratios, and how many candidate pairs a bin needs.
  final double learnBandwidth;
  final int minLearnPairs;

  /// Pairs further apart in time than this are left out of learning: most
  /// of them are two different buses.
  final double learnMaxTakenMin;
  final double minFactor;
  final double maxFactor;

  /// Pairs shorter than this teach nothing: a minute off ruins the ratio.
  final double minLearnMin;

  /// History for factors, "usually" and headways.
  final int historyDays;

  /// "Usually": a cluster of passes on at least this many days, points
  /// within this many minutes, projected from at most this far upstream.
  final int usualMinDays;
  final double usualClusterMin;
  final double usualMaxProjectMin;

  /// Headway from gaps between passes: gaps of at least minGap, at least
  /// minGaps of them.
  final double minGapMin;
  final int minGaps;

  /// Leave advice: k·σ is taken off the ETA; k is kLong for long headways
  /// and kShort for short ones (missing a bus costs a wait of H).
  final double kLongHeadway;
  final double kShortHeadway;
  final double longHeadwayMin;
  final double shortHeadwayMin;
}
