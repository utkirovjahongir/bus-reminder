/// The two languages of the app; no third (docs/SPEC.md §2).
enum AppLanguage {
  uz,
  ru;

  /// First run: Russian when the phone is Russian, otherwise Uzbek.
  static AppLanguage fromDeviceLanguageCode(String code) =>
      code == 'ru' ? ru : uz;
}
