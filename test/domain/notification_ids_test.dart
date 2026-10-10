import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/planner/notification_ids.dart';
import 'package:vaqtida/domain/time/local_date.dart';

import 'fixtures.dart';

void main() {
  group('ids', () {
    test('unique for every route, day and kind in a 28-day window', () {
      final ids = <int>{};
      for (var routeId = 1; routeId <= 50; routeId++) {
        for (var day = 0; day < 28; day++) {
          for (final kind in NotificationKind.values) {
            ids.add(NotificationIds.of(routeId, friday.addDays(day), kind));
          }
        }
      }
      expect(ids, hasLength(50 * 28 * 2));
    });

    test('stay unique when the window crosses the mod-400 wrap', () {
      // Find the date where epochDay % 400 wraps to 0, and span it.
      var start = friday;
      while (start.epochDay % 400 != 390) {
        start = start.addDays(1);
      }
      final ids = {
        for (var day = 0; day < 28; day++)
          NotificationIds.of(3, start.addDays(day), NotificationKind.remind),
      };
      expect(ids, hasLength(28));
    });

    test('follow the SPEC formula and stay clear of reserved ids', () {
      final date = LocalDate(2026, 10, 9);
      expect(
        NotificationIds.of(7, date, NotificationKind.leaveNow),
        7000 + (date.epochDay % 400) * 2 + 1,
      );
      expect(
        NotificationIds.of(1, date, NotificationKind.remind),
        greaterThanOrEqualTo(1000),
      );
      expect(NotificationIds.testReminder, lessThan(1000));
    });

    test('fit a 32-bit int up to the largest route id', () {
      final top = NotificationIds.of(
        NotificationIds.maxRouteId,
        LocalDate.fromEpochDay(399),
        NotificationKind.leaveNow,
      );
      expect(top, lessThanOrEqualTo(0x7FFFFFFF));
      expect(
        () => NotificationIds.of(0, friday, NotificationKind.remind),
        throwsRangeError,
      );
      expect(
        () => NotificationIds.of(
          NotificationIds.maxRouteId + 1,
          friday,
          NotificationKind.remind,
        ),
        throwsRangeError,
      );
    });
  });

  group('payload', () {
    final payload = NotificationPayload(
      routeId: 7,
      serviceDate: LocalDate(2026, 10, 9),
      kind: NotificationKind.remind,
      contentHash: 'abc',
    );

    test('has the SPEC shape', () {
      expect(
        payload.encode(),
        '{"v":1,"r":7,"d":"2026-10-09","k":"remind","h":"abc"}',
      );
    });

    test('round-trips', () {
      expect(NotificationPayload.decode(payload.encode()), payload);
      final leave = NotificationPayload(
        routeId: 2,
        serviceDate: LocalDate(2026, 12, 31),
        kind: NotificationKind.leaveNow,
        contentHash: 'x',
      );
      expect(NotificationPayload.decode(leave.encode()), leave);
    });

    test('anything else decodes to null instead of crashing a tap', () {
      for (final raw in [
        null,
        '',
        'not json',
        '[]',
        '{"v":2,"r":7,"d":"2026-10-09","k":"remind","h":"abc"}',
        '{"v":1,"r":"7","d":"2026-10-09","k":"remind","h":"abc"}',
        '{"v":1,"r":7,"d":"2026-02-30","k":"remind","h":"abc"}',
        '{"v":1,"r":7,"d":"2026-10-09","k":"snooze","h":"abc"}',
        '{"v":1,"r":7,"d":"2026-10-09","k":"remind"}',
      ]) {
        expect(NotificationPayload.decode(raw), isNull, reason: raw);
      }
    });
  });
}
