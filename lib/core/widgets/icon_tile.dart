import 'package:flutter/widgets.dart';

import '../theme/app_colors.dart';
import 'app_icon.dart';

/// A rounded square holding an icon (designs 01, 02): filled `signal` with
/// a dark icon, or [outlined] in `tile` for optional things.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.size = 44,
    this.iconSize = 22,
    this.outlined = false,
  });

  final AppIcons icon;
  final double size;
  final double iconSize;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: outlined ? null : AppColors.signal,
        borderRadius: BorderRadius.circular(size * 0.31),
        border: outlined
            ? Border.all(color: AppColors.tile, width: size > 48 ? 2 : 1.5)
            : null,
      ),
      child: Center(
        child: AppIcon(
          icon,
          size: iconSize,
          strokeWidth: 2.2,
          color: outlined ? AppColors.tile : AppColors.onLight,
        ),
      ),
    );
  }
}
