import 'dart:ui';

/// The colour tokens of docs/DESIGN.md. Widgets take colours from here or
/// from the theme built on it, never from Material's palette.
abstract final class AppColors {
  /// Screen background ("asphalt").
  static const bg = Color(0xFF111311);

  /// Lock-screen and notification previews.
  static const bgDeep = Color(0xFF0A0C0A);

  /// Cards, inputs, chips.
  static const surface = Color(0xFF1C201C);

  /// Bottom navigation.
  static const surfaceNav = Color(0xFF161916);

  /// 1 px borders, dividers, switches that are off.
  static const border = Color(0xFF2B302B);

  static const text = Color(0xFFF2F4EF);
  static const textMuted = Color(0xFFA3ABA3);

  /// Leave time, primary buttons, selected state. Text on it is [onLight].
  static const signal = Color(0xFFFFD23F);

  /// Secondary accent: bus badges, selected days, "granted", links.
  static const tile = Color(0xFF2EC4B6);

  /// Errors and warnings; the orange hero option of the design canvas.
  static const alert = Color(0xFFFF8A3D);

  /// Text on [signal], [tile] and light notification cards.
  static const onLight = Color(0xFF111311);
}
