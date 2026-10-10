import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_icon.dart';

/// Design 05–07: a 44×44 `surface` square with a chevron.
class BackSquareButton extends StatelessWidget {
  const BackSquareButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: MaterialLocalizations.of(context).backButtonTooltip,
      button: true,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: const SizedBox.square(
            dimension: 44,
            child: Center(
              child: AppIcon(
                AppIcons.back,
                size: 20,
                strokeWidth: 2.2,
                color: AppColors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
