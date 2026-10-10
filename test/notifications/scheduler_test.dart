import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/l10n/app_language.dart';
import 'package:vaqtida/domain/model/occurrence.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/planner/notification_ids.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';
import 'package:vaqtida/notifications/notification_responder.dart';
import 'package:vaqtida/notifications/test_trip.dart';

import '../domain/fixtures.dart';
import '../support/test_services.dart';

void main() {
  late TestServices t;
  late DateTime now;

  setUp(() async {
    now = tk(friday, 7, 0);
    t = await TestServices.create(clock: Clock(() => now));
  });
  tearDown(() => t.close());

  Future<int> addRoute({
    int busTime = 8 * 60 + 20,
    bool paused = false,
    dynamic recurrence = const Daily(),
  }) => t.services.routes.save(
    route(
      id: 0,
      busTime: busTime,
      paused: paused,
      recurrence: recurrence as Recurrence,
    ),
    now: now,
  );

  Iterable<NotificationRequest> scheduled() =>
      t.gateway.scheduled.values.map((e) => e.$1);

  test('nothing to do on an empty database', () async {
    final r = await t.services.scheduler.reconcile('start');
    expect((r.scheduled, r.cancelled, r.kept), (0, 0, 0));
    expect(t.gateway.scheduled, isEmpty);
  });

  test(
    'schedules 28 days of a daily route, with payloads that decode',
    () async {
      final id = await addRoute();
      final r = await t.services.scheduler.reconcile('start');
      expect(r.scheduled, 56);
      expect(t.gateway.scheduled, hasLength(56));

      final first = t
          .gateway
          .scheduled[NotificationIds.of(id, friday, NotificationKind.remind)]!;
      expect(first.$1.title, '10 daqiqadan keyin chiqing');
      expect(hm(first.$1.fireAt), '08:01');
      expect(first.$2, ScheduleMode.exactAllowWhileIdle);
      final payload = NotificationPayload.decode(first.$1.payload)!;
      expect((payload.routeId, payload.serviceDate), (id, friday));
    },
  );

  test('is idempotent: a second run keeps everything', () async {
    await addRoute();
    await t.services.scheduler.reconcile('a');
    final r = await t.services.scheduler.reconcile('b');
    expect((r.scheduled, r.cancelled, r.kept), (0, 0, 56));
  });

  test('two runs at once end the same as one', () async {
    await addRoute();
    final [a, b] = await Future.wait([
      t.services.scheduler.reconcile('a'),
      t.services.scheduler.reconcile('b'),
    ]);
    expect(a.scheduled, 56);
    expect((b.scheduled, b.kept), (0, 56));
  });

  test(
    'turning the second reminder off cancels only "Hozir chiqing"',
    () async {
      await addRoute();
      await t.services.scheduler.reconcile('start');
      await t.services.settings.save(
        t.settings.copyWith(secondReminder: false),
      );
      final r = await t.services.scheduler.reconcile('ikkinchi eslatma');
      expect((r.cancelled, r.kept, r.scheduled), (28, 28, 0));
    },
  );

  test('sound off moves every reminder to the silent channels', () async {
    await addRoute();
    await t.services.scheduler.reconcile('start');
    await t.services.settings.save(t.settings.copyWith(sound: false));
    final r = await t.services.scheduler.reconcile('ovoz');
    expect(r.scheduled, 56);
    expect(scheduled().map((n) => n.channel).toSet(), {
      ReminderChannel.remindSilent,
      ReminderChannel.leaveNowSilent,
    });
  });

  test('a language change rewrites the text', () async {
    await addRoute();
    await t.services.scheduler.reconcile('start');
    await t.services.settings.save(
      t.settings.copyWith(language: AppLanguage.ru),
    );
    final r = await t.services.scheduler.reconcile('til');
    expect(r.scheduled, 56);
    expect(scheduled().first.title, startsWith('Выходите'));
  });

  test('without exact alarms: inexact, then exact once granted', () async {
    t.gateway.exactAllowed = false;
    await addRoute();
    final before = await t.services.scheduler.reconcile('start');
    expect(before.inexact, isTrue);
    expect(
      t.gateway.scheduled.values.first.$2,
      ScheduleMode.inexactAllowWhileIdle,
    );

    t.gateway.exactAllowed = true;
    final after = await t.services.scheduler.reconcile('ruxsat');
    expect(after.inexact, isFalse);
    expect(after.scheduled, 56); // the mode is part of the content hash
    expect(
      t.gateway.scheduled.values.first.$2,
      ScheduleMode.exactAllowWhileIdle,
    );
  });

  test(
    'removed routes lose their reminders; test trips are left alone',
    () async {
      final id = await addRoute();
      await t.services.scheduler.reconcile('start');
      final test = TestTrip.requests(
        busAt: tk(friday, 9, 0),
        mode: ScheduleMode.alarmClock,
        language: 'uz',
        l10n: l10nForCode('uz'),
      );
      for (final r in test) {
        await t.gateway.schedule(r, ScheduleMode.alarmClock);
      }

      await t.services.routes.delete(id);
      final r = await t.services.scheduler.reconcile('oʻchirildi');
      expect(r.cancelled, 56);
      expect(t.gateway.scheduled.keys, unorderedEquals(test.map((r) => r.id)));
    },
  );

  test('paused routes are cancelled, resumed ones come back', () async {
    final id = await addRoute();
    await t.services.scheduler.reconcile('start');
    await t.services.routes.setPaused(id, true, now: now);
    expect((await t.services.scheduler.reconcile('pauza')).cancelled, 56);
    await t.services.routes.setPaused(id, false, now: now);
    expect((await t.services.scheduler.reconcile('davom')).scheduled, 56);
  });

  test('archives finished one-time routes and drops old overrides', () async {
    final id = await addRoute(recurrence: Once(friday));
    await t.services.overrides.save(
      OccurrenceOverride(routeId: id, serviceDate: friday.addDays(-3)),
    );
    now = tk(friday, 9, 0);
    final r = await t.services.scheduler.reconcile('start');
    expect(r.archived, 1);
    expect((await t.services.routes.byId(id))!.archivedAt, isNotNull);
    expect(await t.services.overrides.since(friday.addDays(-10)), isEmpty);
  });

  test('records when and why it ran', () async {
    await t.services.scheduler.reconcile('start');
    final s = await t.services.settings.load(deviceLanguageCode: 'uz');
    expect(s.lastReconcileAt, now);
    expect(s.lastReconcileReason, 'start');
    expect(t.log.lines.last, startsWith('reconcile (start): '));
  });

  group('on resume', () {
    test('skips a fresh run, runs a stale one', () async {
      await t.services.scheduler.reconcile('start');
      expect(await t.services.scheduler.reconcileIfStale('resume'), isNull);
      now = now.add(const Duration(minutes: 2));
      expect(await t.services.scheduler.reconcileIfStale('resume'), isNotNull);
    });

    test('runs at once when the exact-alarm permission changed', () async {
      t.gateway.exactAllowed = false;
      await t.services.scheduler.reconcile('start');
      t.gateway.exactAllowed = true;
      expect(await t.services.scheduler.reconcileIfStale('resume'), isNotNull);
    });
  });
}
