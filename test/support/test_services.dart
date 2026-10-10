import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:vaqtida/app.dart';
import 'package:vaqtida/core/di/app_services.dart';
import 'package:vaqtida/core/di/providers.dart';
import 'package:vaqtida/data/db/app_database.dart';
import 'package:vaqtida/data/settings/app_settings.dart';

import '../notifications/fakes.dart';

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
  late AppSettings settings;

  AppDatabase get db => services.db;

  Future<void> close() => db.close();

  /// The app as main() builds it, on these services.
  Widget app({List<Override> overrides = const []}) => ProviderScope(
    overrides: [
      appServicesProvider.overrideWithValue(services),
      initialSettingsProvider.overrideWithValue(settings),
      ...overrides,
    ],
    child: const VaqtidaApp(),
  );
}
