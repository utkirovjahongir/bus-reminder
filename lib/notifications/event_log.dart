import 'dart:io';

import 'package:clock/clock.dart';
import 'package:path_provider/path_provider.dart';

import '../core/time/date_text.dart';
import '../domain/time/tashkent.dart';

/// A short log of notification events, written by the app and by the
/// background isolate alike; Diagnostika shows and shares it.
abstract interface class EventLog {
  Future<void> add(String event);

  /// Newest first.
  Future<List<String>> read();

  Future<void> clear();
}

/// [EventLog] in a text file in the app's support directory. Appends are
/// whole lines, so the two isolates can write at the same time.
final class FileEventLog implements EventLog {
  FileEventLog({Future<Directory> Function()? directory, Clock? clock})
    : _directory = directory ?? getApplicationSupportDirectory,
      _clock = clock ?? const Clock();

  static const fileName = 'notification_log.txt';

  /// Older lines are dropped when the log is read past this.
  static const maxLines = 300;

  final Future<Directory> Function() _directory;
  final Clock _clock;

  Future<File> get _file async =>
      File('${(await _directory()).path}${Platform.pathSeparator}$fileName');

  /// Writes in this isolate, one after another. Dart's append mode seeks to
  /// the end and then writes, so two lines added at once could land on the
  /// same offset and one was lost (seen on the emulator, 2026-10-11).
  static Future<void> _writes = Future.value();

  @override
  Future<void> add(String event) {
    final now = _clock.now();
    final seconds = (now.toUtc().second).toString().padLeft(2, '0');
    final line = '${Tashkent.dateOf(now)} ${clockTime(now)}:$seconds $event';
    final write = _writes.then(
      (_) async => (await _file).writeAsString(
        '$line\n',
        mode: FileMode.append,
        flush: true,
      ),
    );
    _writes = write.then(
      (_) {},
      onError: (Object _) {},
    ); // a failure ends there
    return write;
  }

  @override
  Future<List<String>> read() async {
    final file = await _file;
    if (!await file.exists()) return const [];
    final lines = (await file.readAsLines())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.length > maxLines) {
      final kept = lines.sublist(lines.length - maxLines);
      await file.writeAsString('${kept.join('\n')}\n', flush: true);
      return kept.reversed.toList();
    }
    return lines.reversed.toList();
  }

  @override
  Future<void> clear() async {
    final file = await _file;
    if (await file.exists()) await file.delete();
  }
}
