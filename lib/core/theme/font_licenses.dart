import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Puts the OFL licences of the bundled fonts on Flutter's licences page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final family in ['Unbounded', 'GolosText']) {
      final text = await rootBundle.loadString('assets/fonts/$family-OFL.txt');
      yield LicenseEntryWithLineBreaks([family], text);
    }
  });
}
