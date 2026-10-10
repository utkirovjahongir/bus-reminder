import 'dart:convert';

import 'notification_gateway.dart';

/// FNV-1a, 32-bit, as 8 hex digits: stable across runs and Dart versions,
/// unlike `String.hashCode`, so a stored payload can be compared later.
String contentHash(String text) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(text)) {
    hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

/// Everything that, when changed, means the notification must be scheduled
/// again: time, text, buttons, channel and the mode Android will use.
String requestFingerprint(NotificationRequest r, ScheduleMode mode) => [
  r.channel.id,
  r.fireAt.toUtc().toIso8601String(),
  r.expiresAt?.toUtc().toIso8601String() ?? '',
  r.title,
  r.body,
  for (final b in r.buttons) '${b.id}=${b.label}',
  mode.name,
].join('|');
