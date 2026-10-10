import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// lib/domain is plain Dart with an injected clock (docs/SPEC.md §1), so it
/// runs in the notification isolate and tests without Flutter.
void main() {
  final files = Directory('lib/domain')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('there is domain code to check', () {
    expect(files, isNotEmpty);
  });

  test('no Flutter imports and no wall clock in lib/domain', () {
    for (final file in files) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:flutter')), reason: file.path);
      expect(source, isNot(contains('DateTime.now(')), reason: file.path);
      expect(source, isNot(contains('dart:ui')), reason: file.path);
    }
  });
}
