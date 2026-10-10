import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/arrival/arrival_source.dart';
import 'package:vaqtida/domain/model/occurrence.dart';
import 'package:vaqtida/domain/planner/notification_ids.dart';
import 'package:vaqtida/domain/planner/occurrences.dart';
import 'package:vaqtida/notifications/notification_gateway.dart';
import 'package:vaqtida/notifications/notification_responder.dart';
import 'package:vaqtida/notifications/reminder_content.dart';

import '../domain/fixtures.dart';

void main() {
  final uz = l10nForCode('uz');
  final ru = l10nForCode('ru');
  // The design's trip: bus 51 at Novza 08:20, walk 7, buffer 2, lead 10.
  final Occurrence trip = occurrenceOn(
    route(),
    friday,
    busTimes: const RouteBusTimes(),
  )!;

  group('the design 04 text, in Uzbek', () {
    test('first reminder', () {
      final text = reminderText(NotificationKind.remind, trip, uz);
      expect(text.title, '10 daqiqadan keyin chiqing');
      expect(
        text.body,
        '51-avtobus Novza bekatida 08:20 da boʻladi. '
        'Bekatgacha 7 daqiqa yurasiz.',
      );
    });

    test('"Hozir chiqing": the bus is walk + buffer away', () {
      final text = reminderText(NotificationKind.leaveNow, trip, uz);
      expect(text.title, 'Hozir chiqing');
      expect(text.body, '51-avtobus 9 daqiqada bekatda.');
    });
  });

  group('Russian, with plurals', () {
    test('the same trip', () {
      final remind = reminderText(NotificationKind.remind, trip, ru);
      expect(remind.title, 'Выходите через 10 минут');
      expect(
        remind.body,
        'Автобус 51 будет на остановке «Novza» в 08:20. '
        'Идти до остановки 7 минут.',
      );
      final leave = reminderText(NotificationKind.leaveNow, trip, ru);
      expect(leave.title, 'Выходите сейчас');
      expect(leave.body, 'Автобус 51 будет на остановке через 9 минут.');
    });

    test('минуту, минуты, минут', () {
      expect(ru.notifRemindTitle(1), 'Выходите через 1 минуту');
      expect(ru.notifRemindTitle(2), 'Выходите через 2 минуты');
      expect(ru.notifRemindTitle(5), 'Выходите через 5 минут');
      expect(ru.notifRemindTitle(21), 'Выходите через 21 минуту');
      expect(ru.notifRemindTitle(25), 'Выходите через 25 минут');
    });
  });

  group('requests', () {
    NotificationRequest request(
      NotificationKind kind, {
      ReminderSound? sound = ReminderSound.phone,
    }) => reminderRequest(
      id: 42,
      kind: kind,
      trip: trip,
      l10n: uz,
      sound: sound,
      payload: 'p',
    );

    test('fire at remindAt and leaveAt, and expire when the bus comes', () {
      expect(hm(request(NotificationKind.remind).fireAt), '08:01');
      expect(hm(request(NotificationKind.leaveNow).fireAt), '08:11');
      expect(request(NotificationKind.remind).expiresAt, trip.busAt);
    });

    test('only the first reminder has Chiqdim and Keyingi avtobus', () {
      expect(
        request(NotificationKind.remind).buttons.map((b) => (b.id, b.label)),
        [
          (NotificationButtons.left, 'Chiqdim'),
          (NotificationButtons.nextBus, 'Keyingi avtobus'),
        ],
      );
      expect(request(NotificationKind.leaveNow).buttons, isEmpty);
    });

    test('the Sound setting picks the channel', () {
      expect(request(NotificationKind.remind).channel, ReminderChannel.remind);
      expect(
        request(NotificationKind.remind, sound: null).channel,
        ReminderChannel.remindSilent,
      );
      expect(
        request(NotificationKind.leaveNow, sound: null).channel,
        ReminderChannel.leaveNowSilent,
      );
    });

    test('each app sound has its own pair of channels', () {
      final bell = request(NotificationKind.remind, sound: ReminderSound.bell);
      expect(bell.channel.id, 'remind_bell');
      expect(bell.channel.sound!.raw, 'reminder_bell');
      expect(
        request(
          NotificationKind.leaveNow,
          sound: ReminderSound.harp,
        ).channel.id,
        'leave_now_harp',
      );
      // The phone's own sound keeps the first ids.
      expect(ReminderChannel.remind.id, 'remind');
      expect(ReminderChannel.leaveNowSilent.id, 'leave_now_silent');
      expect(ReminderSound.phone.raw, isNull);
    });
  });

  test('channel ids read back, unknown ones are not ours', () {
    for (final kind in NotificationKind.values) {
      for (final sound in [null, ...ReminderSound.values]) {
        final channel = ReminderChannel.forKind(kind, sound: sound);
        expect(ReminderChannel.fromId(channel.id), channel);
      }
    }
    expect(ReminderChannel.fromId('service'), ReminderChannel.service);
    expect(ReminderChannel.fromId('remind_disco'), isNull);
    expect(ReminderChannel.fromId('miscellaneous'), isNull);
    expect(ReminderSound.fromName('nope'), ReminderSound.phone);
  });

  test('every channel has a name in both languages', () {
    for (final channel in ReminderChannel.fixed) {
      expect(channelName(channel, uz), isNotEmpty);
      expect(channelName(channel, ru), isNotEmpty);
    }
    expect(channelName(ReminderChannel.remind, uz), 'Chiqish eslatmasi');
  });

  group('schedule mode', () {
    test('exact modes fall back to inexact without the permission', () {
      for (final mode in [
        ScheduleMode.exactAllowWhileIdle,
        ScheduleMode.alarmClock,
      ]) {
        expect(
          mode.allowedWhen(canScheduleExact: false),
          ScheduleMode.inexactAllowWhileIdle,
        );
        expect(mode.allowedWhen(canScheduleExact: true), mode);
      }
    });

    test('inexact stays inexact', () {
      expect(
        ScheduleMode.inexactAllowWhileIdle.allowedWhen(canScheduleExact: true),
        ScheduleMode.inexactAllowWhileIdle,
      );
    });
  });
}
