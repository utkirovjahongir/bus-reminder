import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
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

  bool locationAllowed = false;

  /// What the user answers Android's location dialog.
  bool grantLocationOnRequest = true;

  @override
  Future<bool> locationGranted() async => locationAllowed;

  int locationRequests = 0;

  @override
  Future<bool> requestLocation() async {
    locationRequests++;
    if (grantLocationOnRequest) locationAllowed = true;
    return locationAllowed;
  }

  final played = <String?>[];

  @override
  Future<void> playSound(String? raw) async => played.add(raw);

  int notificationSettingsOpened = 0;

  @override
  Future<void> openNotificationSettings() async => notificationSettingsOpened++;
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
    final t = TestServices._(services, gateway, log)..clock = clock;
    _open.add(t);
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
  Clock clock = const Clock();

  AppDatabase get db => services.db;

  static final _open = <TestServices>[];
  bool _closed = false;

  /// Safe to call twice: [appTest] closes before the tree goes, tearDown
  /// again after.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _open.remove(this);
    await db.close();
  }

  /// Every database still open, before the widget tree is unmounted.
  static Future<void> closeAll() async {
    for (final t in [..._open]) {
      await t.close();
    }
  }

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
      clockProvider.overrideWithValue(clock),
      ...overrides,
    ],
    child: const VaqtidaApp(),
  );
}

/// [testWidgets] for the whole app. Ends it inside the test body, as drift
/// asks: in tearDown, fake time no longer moves, so drift's stream timers
/// would be reported as pending and close() would wait on them forever.
void appTest(String description, WidgetTesterCallback body) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      // Unmounting cancels every stream (some are paused: Riverpod pauses
      // the hidden tabs, and closing a paused one would never finish).
      // Drift then sets a zero-length timer per stream; pump(zero) runs
      // them (a bare pump() does not move fake time). Then nothing waits.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await TestServices.closeAll();
    }
  });
}
