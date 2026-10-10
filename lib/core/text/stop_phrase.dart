import '../../l10n/generated/app_localizations.dart';

/// A stop name for the Uzbek phrases that add the word "bekat" to it
/// ("{stop} bekati", "{stop} bekatida", "{stop} bekatigacha"). Many OSM
/// names already end in it ("Novza metro bekati"), which gave "Novza metro
/// bekati bekati": the phrase supplies the word, so the name drops it.
/// Russian puts the name in quotes and needs nothing.
String stopForPhrase(AppLocalizations l10n, String name) {
  final trimmed = name.trim();
  if (l10n.localeName != 'uz') return trimmed;
  final stem = _endsInBekat.firstMatch(trimmed)?.group(1);
  return stem ?? trimmed;
}

final _endsInBekat = RegExp(r'^(.+?)\s+bekati?$', caseSensitive: false);
