import '../time/local_date.dart';

enum TapKind {
  /// "Avtobus oʻtdi".
  busPassed,

  /// "Chiqdim".
  left,
}

enum TapSource { home, notification }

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
  final String stopName;
  final String busNumber;

  /// The bus time the user expected, to compare with [at] later.
  final DateTime? scheduledBusAt;
  final TapSource source;
}
