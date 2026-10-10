/// Phone makers grouped by how they treat background apps; decides whether
/// to show the battery guide (docs/PLAN.md, Phase 5; TEST-CHECKLIST.md).
enum PhoneMaker {
  /// Xiaomi, Redmi, POCO (MIUI, HyperOS): autostart off by default.
  xiaomi,

  /// Puts unused apps to sleep.
  samsung,

  /// Tecno, Infinix, itel (HiOS, XOS): very aggressive.
  transsion,
  huawei,

  /// Oppo, Realme, OnePlus, Vivo (ColorOS and relatives).
  bbk,
  other;

  static PhoneMaker fromManufacturer(String manufacturer) =>
      switch (manufacturer.trim().toLowerCase()) {
        'xiaomi' || 'redmi' || 'poco' => xiaomi,
        'samsung' => samsung,
        'tecno' ||
        'tecno mobile' ||
        'infinix' ||
        'infinix mobility limited' ||
        'itel' => transsion,
        'huawei' || 'honor' => huawei,
        'oppo' || 'realme' || 'oneplus' || 'vivo' => bbk,
        _ => other,
      };

  /// Stock Android (Pixel and friends) delivers on time without help.
  bool get needsBatteryGuide => this != other;
}
