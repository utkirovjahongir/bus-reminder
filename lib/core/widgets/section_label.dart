import 'package:flutter/widgets.dart';

import '../theme/app_text.dart';

/// Uppercase muted label above a group (DESIGN.md: 13 / 600, spacing 0.6).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text.toUpperCase(), style: AppText.sectionLabel),
    );
  }
}
