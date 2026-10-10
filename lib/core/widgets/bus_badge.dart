import 'package:flutter/widgets.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

enum BusBadgeStyle {
  /// 44 square, `tile` fill: a repeating route (design 03 list).
  tile,

  /// 44 square, `tile` outline: a one-time route.
  outline,

  /// Small dark label with coloured text, inside the hero card.
  onHero,
}

/// The bus number in Unbounded 13 / 700 (design 03).
class BusBadge extends StatelessWidget {
  const BusBadge(
    this.number, {
    super.key,
    this.style = BusBadgeStyle.tile,
    this.heroColor = AppColors.signal,
    this.muted = false,
  });

  final String number;
  final BusBadgeStyle style;

  /// The hero's colour, which the [BusBadgeStyle.onHero] text takes.
  final Color heroColor;

  /// A paused route.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final text = AppText.badge.copyWith(fontSize: 13);
    if (style == BusBadgeStyle.onHero) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.onLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(number, style: text.copyWith(color: heroColor)),
      );
    }
    final accent = muted ? AppColors.textMuted : AppColors.tile;
    final filled = style == BusBadgeStyle.tile && !muted;
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? AppColors.tile : null,
        borderRadius: BorderRadius.circular(14),
        border: filled ? null : Border.all(color: accent, width: 1.5),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            number,
            style: text.copyWith(color: filled ? AppColors.onLight : accent),
          ),
        ),
      ),
    );
  }
}
