import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:vaqtida/app.dart';
import 'package:vaqtida/core/di/app_services.dart';
import 'package:vaqtida/core/di/providers.dart';
import 'package:vaqtida/core/system/system_info.dart';
import 'package:vaqtida/data/db/app_database.dart';
import 'package:vaqtida/data/settings/app_settings.dart';

import '../notifications/fakes.dart';

/// A phone with no battery limits worth a guide unless told otherwise.
class FakeSystemInfo implements SystemInfo {
  FakeSystemInfo({this.maker = 'Google', this.batteryFree = false});

  String maker;
  bool batteryFree;
  int settingsOpened = 0;

  @override
  Future<String> summary() async => '$maker Phone · Android 14 (API 34)';

  @override
  Future<String> manufacturer() async => maker;

  @override
  Future<bool> batteryUnrestricted() async => batteryFree;

  @override
  Future<bool> openAppSettingsPage() async {
    settingsOpened++;
    return true;
  }
}

/// The real object graph on an in-memory database, a fake Android and a
/// log in memory.
class TestServices {
  TestServices._(this.services, this.gateway, this.log);

  static Future<TestServices> create({
    String phoneLanguage = 'uz',
    bool exactAllowed = true,
    Clock clock = const Clock(),
    QueryExecutor? executor,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final gateway = FakeGateway(exactAllowed: exactAllowed);
    final log = MemoryLog();
    final services = AppServices(
      db: AppDatabase(executor ?? NativeDatabase.memory()),
      gateway: gateway,
      log: log,
      deviceLanguageCode: phoneLanguage,
      clock: clock,
    );
    final t = TestServices._(services, gateway, log);
    t.settings = await services.settings.load(
      deviceLanguageCode: phoneLanguage,
    );
    return t;
  }

  final AppServices services;
  final FakeGateway gateway;
  final MemoryLog log;
  final system = FakeSystemInfo();
  late AppSettings settings;

  AppDatabase get db => services.db;

  Future<void> close() => db.close();

  /// Starts the app past Kirish and Ruxsatlar, as on a second launch.
  Future<void> skipOnboarding() async {
    settings = settings.copyWith(onboardingDone: true);
    await services.settings.save(settings);
  }

  /// Reads the stored settings again, as a restart would.
  Future<AppSettings> storedSettings() =>
      services.settings.load(deviceLanguageCode: 'uz');

  /// The app as main() builds it, on these services.
  Widget app({List<Override> overrides = const []}) => ProviderScope(
    overrides: [
      appServicesProvider.overrideWithValue(services),
      initialSettingsProvider.overrideWithValue(settings),
      systemInfoProvider.overrideWithValue(system),
      ...overrides,
    ],
    child: const VaqtidaApp(),
  );
}
