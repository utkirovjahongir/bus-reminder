import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/text/stop_phrase.dart';
import 'package:vaqtida/l10n/generated/app_localizations.dart';

void main() {
  final uz = lookupAppLocalizations(const Locale('uz'));
  final ru = lookupAppLocalizations(const Locale('ru'));

  test('an Uzbek phrase does not say "bekati bekati"', () {
    expect(
      uz.stopLabel(stopForPhrase(uz, 'Novza metro bekati')),
      'Novza metro bekati',
    );
    expect(
      uz.walkQuestion(stopForPhrase(uz, 'Chorsu bekat ')),
      'Uydan Chorsu bekatigacha necha daqiqa yurasiz?',
    );
    expect(uz.stopLabel(stopForPhrase(uz, 'Novza')), 'Novza bekati');
    // Only a trailing word is dropped.
    expect(stopForPhrase(uz, 'Bekat'), 'Bekat');
    expect(stopForPhrase(uz, 'Bekatlar maydoni'), 'Bekatlar maydoni');
  });

  test('Russian keeps the name as it is', () {
    expect(stopForPhrase(ru, 'Novza metro bekati'), 'Novza metro bekati');
  });
}
