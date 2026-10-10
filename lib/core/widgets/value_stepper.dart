import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// −/+ around a value (design 06). [big]: the walking-time card, 56 buttons
/// and a 72 `signal` number with a filled +; otherwise 44 outlined buttons
/// and a 22 number with its unit inline. A null callback disables the side.
class ValueStepper extends StatelessWidget {
  const ValueStepper({
    super.key,
    required this.value,
    required this.unit,
    required this.onMinus,
    required this.onPlus,
    required this.minusLabel,
    required this.plusLabel,
    this.big = false,
  });

  final String value;
  final String unit;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final String minusLabel;
  final String plusLabel;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final size = big ? 56.0 : 44.0;
    final minus = _StepButton(
      symbol: '−',
      label: minusLabel,
      size: size,
      onPressed: onMinus,
    );
    final plus = _StepButton(
      symbol: '+',
      label: plusLabel,
      size: size,
      filled: big,
      onPressed: onPlus,
    );

    if (big) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          minus,
          const SizedBox(width: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 120),
            child: Column(
              children: [
                Text(
                  value,
                  style: AppText.countdown.copyWith(
                    fontSize: 72,
                    letterSpacing: -3,
                    color: AppColors.signal,
                  ),
                ),
                Text(unit, style: AppText.cardBody),
              ],
            ),
          ),
          const SizedBox(width: 18),
          plus,
        ],
      );
    }
    // A word ("Bilmayman") reads as text, not as a big number.
    final numeric = int.tryParse(value) != null;
    return Row(
      children: [
        minus,
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text.rich(
                TextSpan(
                  text: value,
                  style: numeric
                      ? AppText.badge.copyWith(fontSize: 22)
                      : AppText.cardTitle.copyWith(color: AppColors.textMuted),
                  children: [
                    if (unit.isNotEmpty)
                      TextSpan(
                        text: ' $unit',
                        style: AppText.label.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
        plus,
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.symbol,
    required this.label,
    required this.size,
    required this.onPressed,
    this.filled = false,
  });

  final String symbol;
  final String label;
  final double size;
  final bool filled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(size > 48 ? 18 : 14);
    return Semantics(
      label: label,
      button: true,
      enabled: enabled,
      child: Material(
        color: filled && enabled ? AppColors.signal : AppColors.bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: filled && enabled
              ? BorderSide.none
              : const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  onPressed!();
                }
              : null,
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: ExcludeSemantics(
                child: Text(
                  symbol,
                  style: AppText.bodyStrong.copyWith(
                    fontSize: size > 48 ? 26 : 20,
                    color: !enabled
                        ? AppColors.border
                        : (filled ? AppColors.onLight : AppColors.text),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
