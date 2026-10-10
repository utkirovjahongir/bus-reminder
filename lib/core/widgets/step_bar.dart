import 'package:flutter/widgets.dart';

import '../theme/app_colors.dart';

/// Onboarding progress (design 02): [count] 4 px segments, the first
/// [done] in `signal`.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.done, this.count = 3});

  final int done;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$done / $count',
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: i < done ? AppColors.signal : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
