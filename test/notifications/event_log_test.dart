import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/notifications/event_log.dart';

import '../domain/fixtures.dart';

void main() {
  late Directory dir;
  late FileEventLog log;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('vaqtida_log');
    log = FileEventLog(
      directory: () async => dir,
      clock: Clock.fixed(tk(friday, 8, 1, 3)),
    );
  });

  tearDown(() => dir.delete(recursive: true));

  test('lines carry the Tashkent time and come back newest first', () async {
    await log.add('first');
    await log.add('second');
    expect(await log.read(), [
      '2026-10-09 08:01:03 second',
      '2026-10-09 08:01:03 first',
    ]);
  });

  test('lines added at the same moment all stay', () async {
    // Without the write queue some of these landed on the same offset.
    await Future.wait([for (var i = 0; i < 20; i++) log.add('at once $i')]);
    final lines = await log.read();
    expect(lines, hasLength(20));
    expect({for (final l in lines) l.split(' ').last}, hasLength(20));
  });

  test('keeps the last lines only', () async {
    for (var i = 0; i < FileEventLog.maxLines + 5; i++) {
      await log.add('e$i');
    }
    final lines = await log.read();
    expect(lines, hasLength(FileEventLog.maxLines));
    expect(lines.first, endsWith('e${FileEventLog.maxLines + 4}'));
    expect(lines.last, endsWith('e5'));
  });

  test('clear empties it; reading a missing log is fine', () async {
    expect(await log.read(), isEmpty);
    await log.add('x');
    await log.clear();
    expect(await log.read(), isEmpty);
  });
}
