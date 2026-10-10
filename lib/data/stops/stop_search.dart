/// Search folding for stop names (docs/SPEC.md §7): people type "novza",
/// "Novza", "новза", "yoʻl", "yo'l" or "yol" and expect the same stop.
abstract final class StopSearch {
  /// Uzbek-style Cyrillic → Latin. Apostrophes are dropped afterwards, so
  /// ў/ғ become o/g like oʻ/gʻ.
  static const _cyrillic = {
    'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'д': 'd', 'е': 'e', 'ё': 'yo', //
    'ж': 'j', 'з': 'z', 'и': 'i', 'й': 'y', 'к': 'k', 'л': 'l', 'м': 'm',
    'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r', 'с': 's', 'т': 't', 'у': 'u',
    'ф': 'f', 'х': 'x', 'ц': 'ts', 'ч': 'ch', 'ш': 'sh', 'щ': 'sh', 'ъ': '',
    'ы': 'i', 'ь': '', 'э': 'e', 'ю': 'yu', 'я': 'ya', 'ў': 'o', 'қ': 'q',
    'ғ': 'g', 'ҳ': 'h',
  };

  /// Every apostrophe-like character people use in oʻ, gʻ and maʼlumot.
  static final _apostrophes = RegExp('[\'`’‘ʻʼ´]');
  static final _notWord = RegExp('[^a-z0-9]+');

  /// Lower-case Latin words, no apostrophes: "Yoʻnalish № 5" → [yonalish, 5].
  static List<String> words(String text) {
    final buffer = StringBuffer();
    for (final rune in text.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      buffer.write(_cyrillic[char] ?? char);
    }
    return buffer
        .toString()
        .replaceAll(_apostrophes, '')
        .split(_notWord)
        .where((w) => w.isNotEmpty)
        .toList();
  }

  /// The stored key: every word of every name, each after a space, so
  /// `LIKE '% word%'` is a prefix match on any word.
  static String key(Iterable<String> names) =>
      ' ${{for (final name in names) ...words(name)}.join(' ')} ';
}
