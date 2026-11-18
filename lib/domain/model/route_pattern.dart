/// One bus in one direction: the stops it calls at, in order
/// (docs/SPEC.md §7, Route patterns). Named `RoutePattern` because
/// `dart:core` already has a `Pattern`.
final class RoutePattern {
  RoutePattern({
    required this.id,
    required this.ref,
    required this.fromUz,
    required this.fromRu,
    required this.toUz,
    required this.toRu,
    required List<String> stopIds,
    required List<int> segmentMetres,
    this.durationMin,
  }) : stopIds = List.unmodifiable(stopIds),
       segmentMetres = List.unmodifiable(segmentMetres),
       _prefix = _prefixSums(segmentMetres) {
    if (stopIds.length < 2 || segmentMetres.length != stopIds.length - 1) {
      throw ArgumentError(
        'A pattern needs 2+ stops and one length between each pair: $id',
      );
    }
  }

  /// `osm:r1234567`.
  final String id;

  /// The bus number in Latin capitals, e.g. `87`, `17T`.
  final String ref;
  final String fromUz;
  final String fromRu;
  final String toUz;
  final String toRu;
  final List<String> stopIds;

  /// Metres from stop k to stop k + 1.
  final List<int> segmentMetres;

  /// One whole trip, from OSM's `duration`; null when unknown.
  final int? durationMin;

  final List<int> _prefix;

  static List<int> _prefixSums(List<int> metres) {
    final sums = [0];
    for (final m in metres) {
      sums.add(sums.last + m);
    }
    return sums;
  }

  int get totalMetres => _prefix.last;

  String to(String languageCode) => languageCode == 'ru' ? toRu : toUz;

  /// Every position of [stopId]: more than one on a loop.
  List<int> indicesOf(String stopId) => [
    for (var i = 0; i < stopIds.length; i++)
      if (stopIds[i] == stopId) i,
  ];

  /// The position a bus seen at [stopId] is at: the first call that is not
  /// the last stop, so a loop's start counts as leaving. Null when this
  /// pattern does not call there, or only ends there.
  int? boardingIndexOf(String stopId) {
    for (final i in indicesOf(stopId)) {
      if (i < stopIds.length - 1) return i;
    }
    return null;
  }

  /// Road metres from position [from] to position [to] (from ≤ to).
  int metresBetween(int from, int to) => _prefix[to] - _prefix[from];
}

/// The directions a user can ride from [stopId] (docs/SPEC.md §7, A
/// route's pattern): [candidates] that call there before their last stop,
/// one per `to` (the one with the most stops), sorted by that name.
List<RoutePattern> directionChoices(
  Iterable<RoutePattern> candidates,
  String stopId,
) {
  final byTo = <String, RoutePattern>{};
  for (final p in candidates) {
    if (p.boardingIndexOf(stopId) == null) continue;
    final same = byTo[p.toUz];
    if (same == null ||
        p.stopIds.length > same.stopIds.length ||
        (p.stopIds.length == same.stopIds.length &&
            p.id.compareTo(same.id) < 0)) {
      byTo[p.toUz] = p;
    }
  }
  return byTo.values.toList()..sort((a, b) => a.toUz.compareTo(b.toUz));
}
