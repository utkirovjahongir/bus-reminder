import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/planner/notification_ids.dart';
import 'package:vaqtida/domain/time/local_date.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';
import 'package:vaqtida/notifications/notification_responder.dart';
import 'package:vaqtida/notifications/test_trip.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';

void main() {
  final uz = l10nForCode('uz');
  final busAt = tk(friday, 8, 20);

  group('test trip', () {
    test('first reminder 11 minutes before the bus, the second 2 after it', () {
      final [remind, leave] = TestTrip.requests(
        busAt: busAt,
        mode: ScheduleMode.exactAllowWhileIdle,
        language: 'uz',
        l10n: uz,
      );
      expect(hm(remind.fireAt), '08:09');
      expect(hm(leave.fireAt), '08:11');
      expect(remind.title, '2 daqiqadan keyin chiqing');
      expect(remind.body, contains('Sinov bekatida 08:20'));
      expect(remind.buttons, hasLength(2));
    });

    test('ids stay in 100–899, apart from route reminders', () {
      for (var minute = 0; minute < 24 * 60; minute += 7) {
        final at = tk(friday, 0, minute);
        for (final kind in NotificationKind.values) {
          expect(TestTrip.idOf(at, kind), inInclusiveRange(100, 899));
        }
      }
      expect(
        TestTrip.idOf(busAt, NotificationKind.remind),
        isNot(TestTrip.idOf(busAt, NotificationKind.leaveNow)),
      );
    });

    test('payload round-trips and is told apart from route payloads', () {
      final payload = TestTripPayload(
        busAt: busAt,
        mode: ScheduleMode.alarmClock,
        language: 'ru',
      );
      final back = TestTripPayload.decode(payload.encode())!;
      expect(back.busAt, busAt);
      expect(back.mode, ScheduleMode.alarmClock);
      expect(back.language, 'ru');

      final route = NotificationPayload(
        routeId: 1,
        serviceDate: LocalDate(2026, 10, 9),
        kind: NotificationKind.remind,
        contentHash: 'h',
      ).encode();
      expect(TestTripPayload.decode(route), isNull);
      expect(NotificationPayload.decode(payload.encode()), isNull);
      for (final raw in [
        null,
        '',
        'x',
        '{"test":1,"b":"x","m":"y","l":"uz"}',
      ]) {
        expect(TestTripPayload.decode(raw), isNull, reason: raw);
      }
    });
  });

  group('responder', () {
    late FakeGateway gateway;
    late MemoryLog log;
    late NotificationResponder responder;
    final now = tk(friday, 8, 10);

    setUp(() {
      gateway = FakeGateway();
      log = MemoryLog();
      responder = NotificationResponder(
        gateway: gateway,
        log: log,
        l10nFor: l10nForCode,
        clock: Clock.fixed(now),
      );
    });

    String testPayload({ScheduleMode mode = ScheduleMode.alarmClock}) =>
        TestTripPayload(busAt: busAt, mode: mode, language: 'uz').encode();

    NotificationEvent press(String? button, String? payload) =>
        NotificationEvent(id: 7, buttonId: button, payload: payload);

    test('a tap is only logged', () async {
      await responder.handle(press(null, testPayload()), background: false);
      expect(log.lines, ['ilova: bosildi #7']);
      expect(gateway.cancelled, isEmpty);
      expect(gateway.shown, isEmpty);
    });

    test('Chiqdim drops "Hozir chiqing" and confirms', () async {
      await responder.handle(
        press(NotificationButtons.left, testPayload()),
        background: true,
      );
      expect(gateway.cancelled, [
        TestTrip.idOf(busAt, NotificationKind.leaveNow),
      ]);
      final confirmation = gateway.shown.single;
      expect(confirmation.id, NotificationIds.testReminder);
      expect(confirmation.channel, ReminderChannel.service);
      expect(confirmation.body, uz.testLeftConfirmed);
      expect(log.lines.first, 'fon: left #7');
    });

    test('Keyingi avtobus moves the trip 15 minutes, same mode', () async {
      await responder.handle(
        press(NotificationButtons.nextBus, testPayload()),
        background: true,
      );
      final next = busAt.add(const Duration(minutes: 15));
      final remindId = TestTrip.idOf(next, NotificationKind.remind);
      final leaveId = TestTrip.idOf(next, NotificationKind.leaveNow);
      expect(gateway.scheduled.keys, unorderedEquals([remindId, leaveId]));
      final (remind, mode) = gateway.scheduled[remindId]!;
      expect(hm(remind.fireAt), '08:24');
      expect(mode, ScheduleMode.alarmClock);
      expect(gateway.shown.single.body, uz.testNextBusConfirmed('08:24'));
      expect(log.lines.last, 'fon: qayta qoʻyildi 08:24 (alarmClock)');
    });

    test('without exact alarms the moved trip is logged as inexact', () async {
      gateway.exactAllowed = false;
      await responder.handle(
        press(NotificationButtons.nextBus, testPayload()),
        background: true,
      );
      expect(
        log.lines.last,
        'fon: qayta qoʻyildi 08:24 (inexactAllowWhileIdle)',
      );
    });

    test('route reminders are only logged until Phase 4', () async {
      final route = NotificationPayload(
        routeId: 3,
        serviceDate: friday,
        kind: NotificationKind.remind,
        contentHash: 'h',
      ).encode();
      await responder.handle(
        press(NotificationButtons.left, route),
        background: true,
      );
      expect(gateway.cancelled, isEmpty);
      expect(gateway.shown, isEmpty);
      expect(log.lines, ['fon: left #7']);
    });
  });
}
