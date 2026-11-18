import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/time/date_text.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/back_square_button.dart';
import '../../core/widgets/section_label.dart';
import '../../core/widgets/surface_card.dart';
import '../../l10n/generated/app_localizations.dart';
import 'ride_recorder_controller.dart';

/// Diagnostika → Yoʻl yozish (docs/SPEC.md §10, Ride recording): pick the
/// route, then tap each stop as the bus passes it.
class RideRecorderScreen extends ConsumerWidget {
  const RideRecorderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final async = ref.watch(rideRecorderProvider);
    final c = ref.read(rideRecorderProvider.notifier);
    final s = async.value;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Row(
              children: [
                BackSquareButton(onPressed: () => context.pop()),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(l10n.rideTitle, style: AppText.screenTitle),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.rideHint,
              style: AppText.bodyMedium.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 20),
            if (s == null)
              const Center(child: CircularProgressIndicator())
            else if (s.options.isEmpty)
              Text(l10n.rideNoRoutes, style: AppText.bodyStrong)
            else ...[
              SectionLabel(l10n.rideWhichRoute),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in s.options)
                    AppChip(
                      label:
                          '${o.route.name} · ${l10n.stopTowards(o.pattern.to(lang))}',
                      selected: identical(s.chosen, o),
                      onTap: () => c.choose(o),
                    ),
                ],
              ),
              if (s.chosen case final chosen?) ...[
                const SizedBox(height: 20),
                SectionLabel(l10n.rideRecorded(s.recorded.length)),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      for (
                        var i = chosen.start;
                        i < chosen.pattern.stopIds.length;
                        i++
                      )
                        _StopRow(
                          name:
                              s.stops.elementAtOrNull(i)?.name(lang) ??
                              chosen.pattern.stopIds[i],
                          time: s.recorded[i],
                          hereLabel: l10n.rideHere,
                          onHere: () => c.record(i, lang),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.name,
    required this.time,
    required this.hereLabel,
    required this.onHere,
  });

  final String name;
  final DateTime? time;
  final String hereLabel;
  final VoidCallback onHere;

  @override
  Widget build(BuildContext context) {
    final at = time;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(name, style: AppText.bodyStrong)),
          const SizedBox(width: 12),
          if (at == null)
            AppChip(label: hereLabel, selected: false, onTap: onHere)
          else
            Text(clockTime(at), style: AppText.badge),
        ],
      ),
    );
  }
}
