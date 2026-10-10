import 'package:flutter/painting.dart';

import 'app_colors.dart';

/// The type scale of docs/DESIGN.md: Unbounded for numbers and titles,
/// Golos Text for everything people read.
abstract final class AppText {
  static const display = 'Unbounded';
  static const body = 'Golos Text';

  /// Digits keep their width, so a ticking countdown does not jump.
  static const _tabular = [FontFeature.tabularFigures()];

  /// The leave countdown on Home.
  static const countdown = TextStyle(
    fontFamily: display,
    fontSize: 88,
    fontWeight: FontWeight.w800,
    letterSpacing: -4,
    height: 1,
    color: AppColors.text,
    fontFeatures: _tabular,
  );

  /// Big times such as 08:20.
  static const timeBig = TextStyle(
    fontFamily: display,
    fontSize: 40,
    fontWeight: FontWeight.w800,
    height: 1.1,
    color: AppColors.text,
    fontFeatures: _tabular,
  );

  /// The Kirish promise.
  static const hero = TextStyle(
    fontFamily: display,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    height: 1.08,
    letterSpacing: -1,
    color: AppColors.text,
  );

  /// Onboarding and wizard titles (designs 02, 05–07).
  static const title = TextStyle(
    fontFamily: display,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    height: 1.15,
    letterSpacing: -0.5,
    color: AppColors.text,
  );

  /// Card headings: 16 / 600.
  static const cardTitle = TextStyle(
    fontFamily: body,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: AppColors.text,
  );

  /// Card explanations: 14 / 1.4, muted.
  static const cardBody = TextStyle(
    fontFamily: body,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: AppColors.textMuted,
  );

  static const screenTitle = TextStyle(
    fontFamily: display,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: AppColors.text,
  );

  /// Bus number badges and small times.
  static const badge = TextStyle(
    fontFamily: display,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
    fontFeatures: _tabular,
  );

  static const bodyLarge = TextStyle(
    fontFamily: body,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: AppColors.text,
  );

  static const bodyMedium = TextStyle(
    fontFamily: body,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: AppColors.text,
  );

  static const bodyStrong = TextStyle(
    fontFamily: body,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: AppColors.text,
  );

  /// Primary button text.
  static const button = TextStyle(
    fontFamily: body,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: AppColors.onLight,
  );

  static const label = TextStyle(
    fontFamily: body,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textMuted,
  );

  /// Uppercase section labels; the caller upper-cases the text.
  static const sectionLabel = TextStyle(
    fontFamily: body,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
    color: AppColors.textMuted,
  );

  static const navLabel = TextStyle(
    fontFamily: body,
    fontSize: 12,
    fontWeight: FontWeight.w500,
  );
}
