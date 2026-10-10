import 'package:flutter/material.dart';

import '../../core/widgets/screen_placeholder.dart';
import '../../l10n/generated/app_localizations.dart';

/// 08 Sozlamalar (Phase 5).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenPlaceholder(title: AppLocalizations.of(context).tabSettings),
    );
  }
}
