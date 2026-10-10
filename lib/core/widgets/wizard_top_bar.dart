import 'package:flutter/widgets.dart';

import '../theme/app_text.dart';
import 'back_square_button.dart';

/// Designs 05–07: back square, "Yangi yoʻnalish · 1 / 3", step title.
class WizardTopBar extends StatelessWidget {
  const WizardTopBar({
    super.key,
    required this.caption,
    required this.title,
    required this.onBack,
  });

  final String caption;
  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Row(
        children: [
          BackSquareButton(onPressed: onBack),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caption, style: AppText.cardBody.copyWith(fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: AppText.cardTitle.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
