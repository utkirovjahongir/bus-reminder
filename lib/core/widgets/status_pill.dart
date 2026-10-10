import 'package:flutter/widgets.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// A small rounded label, e.g. "Berildi" on `tile` (design 02).
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, this.color = AppColors.tile});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          text,
          style: AppText.label.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.onLight,
          ),
        ),
      ),
    );
  }
}
