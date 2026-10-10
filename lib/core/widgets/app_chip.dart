import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// A selectable chip (design 05 bus chips): 48 high, radius 14; selected is
/// `signal`, otherwise `surface` with a 1 px border.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.numeric = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Bus numbers and times use Unbounded.
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    final style = (numeric ? AppText.badge : AppText.bodyStrong).copyWith(
      color: selected ? AppColors.onLight : AppColors.text,
      fontSize: 15,
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.signal : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: selected
              ? BorderSide.none
              : const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(widthFactor: 1, child: Text(label, style: style)),
            ),
          ),
        ),
      ),
    );
  }
}
