import '../../domain/live/crowd_feed.dart';
import '../repositories/tap_repository.dart';

/// The crowd feed until a backend exists (docs/PLAN.md Phase 8 C): only the
/// user's own "Avtobus oʻtdi" taps, already stored by TripService. Enough
/// for "usually 08:23" with no network at all.
final class LocalTapFeed implements CrowdFeed {
  LocalTapFeed(this._taps, {required this.dataVersion});

  final TapRepository _taps;

  /// The stops data version the stored taps' patterns come from.
  final Future<int> Function() dataVersion;

  /// Taps are stored when they happen; nothing to send anywhere yet.
  @override
  Future<void> submit(CrowdSighting sighting) async {}

  @override
  Future<List<CrowdSighting>> recent(
    Set<String> patternIds,
    DateTime since,
  ) async {
    final version = await dataVersion();
    return [
      for (final t in await _taps.busPassedOn(patternIds, since))
        if ((t.patternId, t.stopId) case (final p?, final s?))
          CrowdSighting(
            patternId: p,
            stopId: s,
            dataVersion: version,
            at: t.at,
          ),
    ];
  }
}
