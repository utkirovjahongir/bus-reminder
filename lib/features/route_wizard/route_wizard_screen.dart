import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/back_square_button.dart';
import '../../core/widgets/screen_placeholder.dart';
import '../../l10n/generated/app_localizations.dart';

/// 05 → 06 → 07, the add/edit route wizard (Phase 5).
class RouteWizardScreen extends StatelessWidget {
  const RouteWizardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenPlaceholder(
        title: AppLocalizations.of(context).newRouteTitle,
        leading: BackSquareButton(onPressed: () => context.pop()),
      ),
    );
  }
}
