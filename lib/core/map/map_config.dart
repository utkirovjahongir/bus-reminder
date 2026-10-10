/// Build-time keys from `secrets.json` (`--dart-define-from-file`; the file
/// is git-ignored, `secrets.example.json` shows its shape). Empty in tests and
/// in a build without secrets: step 05 then works by search alone.
abstract final class MapConfig {
  static const mapkitKey = String.fromEnvironment('YANDEX_MAPKIT_API_KEY');

  static bool get hasMap => mapkitKey.isNotEmpty;
}
