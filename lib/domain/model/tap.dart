import '../time/local_date.dart';

enum TapKind {
  /// "Avtobus oʻtdi".
  busPassed,

  /// "Chiqdim".
  left,
}

enum TapSource {
  home,
  notification,

  /// Diagnostika's ride recording: one tap per stop from the bus itself
  /// (docs/SPEC.md §10).
  ride,
}

/// One "Avtobus oʻtdi" or "Chiqdim" press, kept on the phone: the seed of
/// crowd data later (docs/SPEC.md §2).
final class Tap {
  const Tap({
    this.id = 0,
    required this.kind,
    required this.at,
    this.routeId,
    this.serviceDate,
    this.stopId,
    this.patternId,
    required this.stopName,
    required this.busNumber,
    this.scheduledBusAt,
    required this.source,
  });

  /// 0 until stored.
  final int id;
  final TapKind kind;

  /// UTC.
  final DateTime at;
  final int? routeId;
  final LocalDate? serviceDate;
  final String? stopId;

  /// The route's pattern at the time, so the tap can become a crowd
  /// sighting (docs/SPEC.md §10).
  final String? patternId;
  final String stopName;
  final String busNumber;

  /// The bus time the user expected, to compare with [at] later.
  final DateTime? scheduledBusAt;
  final TapSource source;
}
