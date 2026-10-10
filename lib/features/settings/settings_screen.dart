import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/l10n/app_language.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_switch.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_label.dart';
import '../../core/widgets/value_stepper.dart';
import '../../domain/model/bus_route.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../notifications/notification_gateway.dart';
import '../routes/routes_controller.dart';

/// 08 Sozlamalar (design 08). The "share bus passed" switch waits for a
/// backend; Permissions and About are additions.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(appSettingsProvider);
    final c = ref.read(appSettingsProvider.notifier);
    final archived = ref.watch(archivedRoutesProvider).value?.length ?? 0;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                l10n.tabSettings,
                style: AppText.screenTitle.copyWith(letterSpacing: -0.5),
              ),
            ),
            const SizedBox(height: 16),
            _Label(l10n.settingsLanguage),
            _LanguageSegment(
              current: s.language,
              uz: l10n.languageUz,
              ru: l10n.languageRu,
              onPick: c.setLanguage,
            ),
            const SizedBox(height: 18),
            _Label(l10n.settingsDefaults),
            _Group(
              children: [
                _ValueRow(
                  label: l10n.bufferLabel,
                  value: '${s.defaultBufferMin} ${l10n.minShort}',
                  onTap: () => _editDefault(
                    context,
                    title: l10n.bufferLabel,
                    value: s.defaultBufferMin,
                    min: RouteLimits.bufferMin,
                    max: RouteLimits.bufferMax,
                    step: 1,
                    save: (v) => c.setDefaults(bufferMin: v),
                  ),
                ),
                _ValueRow(
                  label: l10n.settingsLead,
                  value: '${s.defaultLeadMin} ${l10n.minShort}',
                  onTap: () => _editDefault(
                    context,
                    title: l10n.settingsLead,
                    value: s.defaultLeadMin,
                    min: RouteLimits.leadMin,
                    max: RouteLimits.leadMax,
                    step: RouteLimits.leadStep,
                    save: (v) => c.setDefaults(leadMin: v),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                l10n.settingsDefaultsHint,
                style: AppText.cardBody.copyWith(fontSize: 13),
              ),
            ),
            const SizedBox(height: 18),
            _Label(l10n.remindersSwitch),
            _Group(
              children: [
                _ToggleRow(
                  label: l10n.settingsSound,
                  hint: l10n.settingsSoundHint,
                  value: s.sound,
                  onChanged: c.setSound,
                ),
                // With the sound off the reminders are silent: nothing to pick.
                if (s.sound)
                  _ValueRow(
                    label: l10n.settingsSoundChoice,
                    value: soundName(s.reminderSound, l10n),
                    muted: true,
                    onTap: () => _pickSound(context, ref, s.reminderSound),
                  ),
                _ToggleRow(
                  label: l10n.settingsSecond,
                  hint: l10n.settingsSecondHint,
                  value: s.secondReminder,
                  onChanged: c.setSecondReminder,
                ),
              ],
            ),
            const SizedBox(height: 18),
            _Group(
              children: [
                _ValueRow(
                  label: l10n.settingsArchive,
                  value: l10n.archiveCount(archived),
                  muted: true,
                  onTap: () => context.push(AppRoutes.archive),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _Group(
              children: [
                _ValueRow(
                  label: l10n.settingsPermissions,
                  value: '',
                  onTap: () => context.push(AppRoutes.permissions),
                ),
                _ValueRow(
                  label: l10n.settingsAbout,
                  value: '',
                  onTap: () => context.push(AppRoutes.about),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickSound(
    BuildContext context,
    WidgetRef ref,
    ReminderSound current,
  ) async {
    final system = ref.read(systemInfoProvider);
    final picked = await showModalBottomSheet<ReminderSound>(
      context: context,
      // Above the tab bar, which would otherwise cover its bottom.
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => _SoundSheet(
        initial: current,
        listen: (sound) => system.playSound(sound.raw),
      ),
    );
    if (picked != null && picked != current) {
      await ref.read(appSettingsProvider.notifier).setReminderSound(picked);
    }
  }

  Future<void> _editDefault(
    BuildContext context, {
    required String title,
    required int value,
    required int min,
    required int max,
    required int step,
    required Future<void> Function(int) save,
  }) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showModalBottomSheet<int>(
      context: context,
      // Above the tab bar, which would otherwise cover its bottom.
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => _DefaultSheet(
        title: title,
        initial: value,
        min: min,
        max: max,
        step: step,
        unit: l10n.minShort,
        done: l10n.done,
        less: l10n.decrease,
        more: l10n.increase,
      ),
    );
    if (picked != null) await save(picked);
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: SectionLabel(text),
  );
}

/// Design 08's card: rows split by 1 px `border` lines.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const Divider(),
            child,
          ],
        ],
      ),
    );
  }
}

/// Label left, value right (`signal` Unbounded, or muted text).
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.muted = false,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(child: Text(label, style: AppText.bodyMedium)),
                if (value.isNotEmpty)
                  Text(
                    value,
                    style: muted
                        ? AppText.cardBody
                        : AppText.badge.copyWith(color: AppColors.signal),
                  )
                else
                  const AppIcon(
                    AppIcons.chevron,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.bodyMedium),
                  const SizedBox(height: 2),
                  Text(hint, style: AppText.cardBody.copyWith(fontSize: 13)),
                ],
              ),
            ),
            AppSwitch(value: value, label: label, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// Design 08 language switch: two 44-high halves in a `surface` frame,
/// the chosen one `tile`.
class _LanguageSegment extends StatelessWidget {
  const _LanguageSegment({
    required this.current,
    required this.uz,
    required this.ru,
    required this.onPick,
  });

  final AppLanguage current;
  final String uz;
  final String ru;
  final ValueChanged<AppLanguage> onPick;

  @override
  Widget build(BuildContext context) {
    Widget half(AppLanguage language, String label) {
      final on = language == current;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: Material(
            color: on ? AppColors.tile : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () => onPick(language),
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 44,
                child: Center(
                  child: Text(
                    label,
                    style: AppText.bodyStrong.copyWith(
                      fontSize: 15,
                      color: on ? AppColors.onLight : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          half(AppLanguage.uz, uz),
          const SizedBox(width: 6),
          half(AppLanguage.ru, ru),
        ],
      ),
    );
  }
}

class _DefaultSheet extends StatefulWidget {
  const _DefaultSheet({
    required this.title,
    required this.initial,
    required this.min,
    required this.max,
    required this.step,
    required this.unit,
    required this.done,
    required this.less,
    required this.more,
  });

  final String title;
  final int initial;
  final int min;
  final int max;
  final int step;
  final String unit;
  final String done;
  final String less;
  final String more;

  @override
  State<_DefaultSheet> createState() => _DefaultSheetState();
}

class _DefaultSheetState extends State<_DefaultSheet> {
  late int _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: AppText.cardTitle),
            const SizedBox(height: 16),
            Center(
              child: ValueStepper(
                big: true,
                value: '$_value',
                unit: widget.unit,
                minusLabel: widget.less,
                plusLabel: widget.more,
                onMinus: _value > widget.min
                    ? () => setState(() => _value -= widget.step)
                    : null,
                onPlus: _value < widget.max
                    ? () => setState(() => _value += widget.step)
                    : null,
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: widget.done,
              onPressed: () => Navigator.of(context).pop(_value),
            ),
          ],
        ),
      ),
    );
  }
}

/// The sound's name in the app language (docs/SPEC.md §4, Sounds).
String soundName(ReminderSound sound, AppLocalizations l10n) => switch (sound) {
  ReminderSound.phone => l10n.soundPhone,
  ReminderSound.bell => l10n.soundBell,
  ReminderSound.chime => l10n.soundChime,
  ReminderSound.beeps => l10n.soundBeeps,
  ReminderSound.harp => l10n.soundHarp,
};

/// Every sound with a ▶ to hear it; a tap on a row picks it and plays it
/// too. Tayyor saves the pick.
class _SoundSheet extends StatefulWidget {
  const _SoundSheet({required this.initial, required this.listen});

  final ReminderSound initial;
  final void Function(ReminderSound sound) listen;

  @override
  State<_SoundSheet> createState() => _SoundSheetState();
}

class _SoundSheetState extends State<_SoundSheet> {
  late ReminderSound _picked = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.settingsSoundChoice, style: AppText.cardTitle),
            const SizedBox(height: 6),
            Text(l10n.soundSheetHint, style: AppText.cardBody),
            const SizedBox(height: 12),
            for (final sound in ReminderSound.values)
              _SoundRow(
                name: soundName(sound, l10n),
                listenLabel: l10n.soundListen(soundName(sound, l10n)),
                picked: sound == _picked,
                onPick: () {
                  setState(() => _picked = sound);
                  widget.listen(sound);
                },
                onListen: () => widget.listen(sound),
              ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: l10n.done,
              onPressed: () => Navigator.of(context).pop(_picked),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoundRow extends StatelessWidget {
  const _SoundRow({
    required this.name,
    required this.listenLabel,
    required this.picked,
    required this.onPick,
    required this.onListen,
  });

  final String name;
  final String listenLabel;
  final bool picked;
  final VoidCallback onPick;
  final VoidCallback onListen;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onPick,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              const SizedBox(width: 4),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: picked ? AppColors.signal : null,
                  border: picked
                      ? null
                      : Border.all(color: AppColors.border, width: 2),
                ),
                child: picked
                    ? const Center(
                        child: AppIcon(
                          AppIcons.check,
                          size: 16,
                          strokeWidth: 3,
                          color: AppColors.onLight,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  name,
                  style: AppText.bodyMedium.copyWith(
                    fontWeight: picked ? FontWeight.w600 : null,
                  ),
                ),
              ),
              // Its own node: a separate action from picking the row.
              Semantics(
                container: true,
                button: true,
                label: listenLabel,
                excludeSemantics: true,
                child: IconButton(
                  onPressed: onListen,
                  icon: const AppIcon(
                    AppIcons.play,
                    size: 22,
                    color: AppColors.tile,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
