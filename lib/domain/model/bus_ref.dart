/// Bus numbers as the stops data writes them (docs/SPEC.md §7): Latin
/// capitals, so a typed "17т" finds the pattern of "17T". The stops
/// importer (tool/stops) uses the same functions.
library;

/// Cyrillic letters that look Latin, as mappers mix them in refs ("9Т").
const _lookalikes = {
  'А': 'A', 'В': 'B', 'Е': 'E', 'К': 'K', 'М': 'M', 'Н': 'H', 'О': 'O', //
  'Р': 'P', 'С': 'C', 'Т': 'T', 'Х': 'X', 'У': 'Y',
};

/// "9т" / "9Т" → "9T": one spelling per bus, in Latin capitals.
String normalizeBusRef(String ref) =>
    ref.trim().toUpperCase().split('').map((c) => _lookalikes[c] ?? c).join();

/// "2" < "10" < "17T" < "51" (numbers by value, then the suffix).
int compareBusNumbers(String a, String b) {
  final ma = RegExp(r'^(\d+)(.*)$').firstMatch(a);
  final mb = RegExp(r'^(\d+)(.*)$').firstMatch(b);
  if (ma != null && mb != null) {
    final byNumber = int.parse(ma[1]!).compareTo(int.parse(mb[1]!));
    return byNumber != 0 ? byNumber : ma[2]!.compareTo(mb[2]!);
  }
  if (ma != null) return -1;
  if (mb != null) return 1;
  return a.compareTo(b);
}
