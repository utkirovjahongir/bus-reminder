import 'package:flutter/widgets.dart';

import '../theme/app_colors.dart';

/// `surface` card with a 1 px border (designs 01, 02, 08). [highlighted]
/// is the 1.5 px `signal` border of a card that still needs the user.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.highlighted = false,
    this.radius = 22,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final bool highlighted;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: highlighted ? AppColors.signal : AppColors.border,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
