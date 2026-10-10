import 'package:flutter/material.dart';

import '../../core/widgets/screen_placeholder.dart';
import '../../l10n/generated/app_localizations.dart';

/// Yoʻnalishlar tab: all routes with pause, edit, delete (Phase 5; no design
/// yet).
class RoutesScreen extends StatelessWidget {
  const RoutesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenPlaceholder(title: AppLocalizations.of(context).tabRoutes),
    );
  }
}
