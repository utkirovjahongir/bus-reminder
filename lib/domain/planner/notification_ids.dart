import 'dart:convert';

import '../time/local_date.dart';

/// The two reminders of a trip (docs/SPEC.md §4).
enum NotificationKind {
  /// "{lead} daqiqadan keyin chiqing", at remindAt.
  remind(0, 'remind'),

  /// "Hozir chiqing", at leaveAt.
  leaveNow(1, 'leaveNow');

  const NotificationKind(this.code, this.wireName);

  /// The last part of the notification id.
  final int code;

  /// The name in the payload.
  final String wireName;

  static NotificationKind? fromWireName(String name) {
    for (final kind in values) {
      if (kind.wireName == name) return kind;
    }
    return null;
  }
}

abstract final class NotificationIds {
  /// The test reminder ("Sinov eslatmasi"). Ids below [firstRouteId] are
  /// reserved for the app itself; reconcile never touches them.
  static const testReminder = 1;

  /// The smallest id a route reminder can have (route 1).
  static const firstRouteId = 1000;

  /// The largest route id whose notification ids still fit a 32-bit int.
  static const maxRouteId = 2147482;

  /// `routeId × 1000 + (epochDay mod 400) × 2 + kind`: unique inside any
  /// 28-day window, the same every time it is computed.
  static int of(int routeId, LocalDate serviceDate, NotificationKind kind) {
    RangeError.checkValueInInterval(routeId, 1, maxRouteId, 'routeId');
    return routeId * 1000 + (serviceDate.epochDay % 400) * 2 + kind.code;
  }
}

/// What a scheduled notification carries, so a tap or an action knows its
/// trip and reconcile can tell a changed text from an unchanged one.
final class NotificationPayload {
  const NotificationPayload({
    required this.routeId,
    required this.serviceDate,
    required this.kind,
    required this.contentHash,
  });

  static const version = 1;

  final int routeId;
  final LocalDate serviceDate;
  final NotificationKind kind;

  /// Hash of the text and channel, made by the scheduler.
  final String contentHash;

  /// `{"v":1,"r":routeId,"d":"2026-10-09","k":"remind","h":"<hash>"}`.
  String encode() => jsonEncode({
    'v': version,
    'r': routeId,
    'd': serviceDate.toIso(),
    'k': kind.wireName,
    'h': contentHash,
  });

  /// Null for anything that is not a payload of this version: an old or
  /// foreign notification must never crash a tap handler.
  static NotificationPayload? decode(String? raw) {
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json case {
        'v': version,
        'r': final int routeId,
        'd': final String date,
        'k': final String kindName,
        'h': final String hash,
      }) {
        final kind = NotificationKind.fromWireName(kindName);
        if (kind == null) return null;
        return NotificationPayload(
          routeId: routeId,
          serviceDate: LocalDate.parse(date),
          kind: kind,
          contentHash: hash,
        );
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationPayload &&
      other.routeId == routeId &&
      other.serviceDate == serviceDate &&
      other.kind == kind &&
      other.contentHash == contentHash;

  @override
  int get hashCode => Object.hash(routeId, serviceDate, kind, contentHash);
}
