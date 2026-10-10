import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// Facts about the phone that decide whether reminders arrive: maker
/// (Xiaomi, Tecno… kill background apps), Android version, battery limits.
class SystemInfo {
  const SystemInfo();

  /// "Xiaomi Redmi Note 12 · Android 14 (API 34) · Vaqtida 0.1.0+1".
  Future<String> summary() async {
    final device = await DeviceInfoPlugin().androidInfo;
    final app = await PackageInfo.fromPlatform();
    return '${device.manufacturer} ${device.model} · '
        'Android ${device.version.release} (API ${device.version.sdkInt}) · '
        'Vaqtida ${app.version}+${app.buildNumber}';
  }

  /// As Android reports it: "Xiaomi", "samsung", "TECNO"…
  Future<String> manufacturer() async =>
      (await DeviceInfoPlugin().androidInfo).manufacturer;

  /// Whether Android exempts the app from battery optimisation.
  Future<bool> batteryUnrestricted() =>
      Permission.ignoreBatteryOptimizations.isGranted;

  /// The app's system settings page (battery, autostart, notifications).
  Future<bool> openAppSettingsPage() => openAppSettings();

  /// "While using the app" location, for the map's locate button. Optional:
  /// nothing about reminders needs it.
  Future<bool> locationGranted() => Permission.locationWhenInUse.isGranted;

  /// Asks Android; false when refused (then the map just stays where it is).
  Future<bool> requestLocation() async =>
      (await Permission.locationWhenInUse.request()).isGranted;

  static const _channel = MethodChannel('uz.twivdev.vaqtida/system');

  /// Plays a reminder sound once, as a notification would (MainActivity.kt);
  /// [raw] null is the phone's own notification sound.
  Future<void> playSound(String? raw) async {
    try {
      await _channel.invokeMethod<bool>('playSound', {'raw': raw});
    } on PlatformException {
      // A preview that cannot play is not worth an error on screen.
    }
  }

  /// The app's notification page (MainActivity.kt), or the app page when a
  /// phone has none.
  Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } on PlatformException {
      await openAppSettings();
    }
  }
}
