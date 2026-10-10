import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/l10n/app_language.dart';
import '../../core/router/app_router.dart';
import '../../core/text/uz_phone.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/icon_tile.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/widgets/text_link_button.dart';
import '../../l10n/generated/app_localizations.dart';

/// 01 Kirish (design 01): the promise, three steps, a phone number with a
/// fixed +998, or starting without one; uz/ru switch.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _phone = TextEditingController();

  String get _digits => UzPhone.digits(_phone.text);

  @override
  void initState() {
    super.initState();
    final saved = ref.read(appSettingsProvider).phone;
    if (saved != null) _phone.text = UzPhone.format(saved);
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    await ref.read(appSettingsProvider.notifier).savePhone(_digits);
    if (mounted) await context.push(AppRoutes.permissions);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appSettingsProvider.select((s) => s.language));
    final steps = [l10n.welcomeStep1, l10n.welcomeStep2, l10n.welcomeStep3];

    return Scaffold(
      body: SafeArea(
        // A plain scrolling list: on a small phone, or with the keyboard up,
        // every button stays reachable.
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                const Row(
                  children: [
                    IconTile(AppIcons.bus, size: 52, iconSize: 28),
                    SizedBox(width: 8),
                    IconTile(
                      AppIcons.clock,
                      size: 52,
                      iconSize: 26,
                      outlined: true,
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Text(l10n.welcomeTitle, style: AppText.hero),
                const SizedBox(height: 10),
                Text(
                  l10n.welcomeLead,
                  style: AppText.bodyLarge.copyWith(
                    color: AppColors.textMuted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 28),
                SurfaceCard(
                  child: Column(
                    children: [
                      for (final (i, step) in steps.indexed) ...[
                        if (i > 0) const SizedBox(height: 12),
                        Row(
                          children: [
                            SizedBox(
                              width: 48,
                              child: Text(
                                '${i + 1}',
                                style: AppText.timeBig.copyWith(
                                  fontSize: 22,
                                  color: AppColors.signal,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                step,
                                style: AppText.bodyMedium.copyWith(
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 28),
                Text(l10n.phoneLabel, style: AppText.label),
                const SizedBox(height: 12),
                _PhoneField(
                  controller: _phone,
                  hint: l10n.phoneHint,
                  onChanged: () => setState(() {}),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.phoneLocalNote,
                  style: AppText.label.copyWith(fontWeight: FontWeight.w400),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: l10n.continueButton,
                  onPressed: UzPhone.isComplete(_digits) ? _continue : null,
                ),
                const SizedBox(height: 4),
                TextLinkButton(
                  label: l10n.startWithoutSignup,
                  color: AppColors.text,
                  onPressed: () => context.push(AppRoutes.permissions),
                ),
                const SizedBox(height: 4),
                _LanguageSwitch(
                  current: language,
                  uz: l10n.languageUz,
                  ru: l10n.languageRu,
                  onPick: ref.read(appSettingsProvider.notifier).setLanguage,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "+998" in its own fixed box, then the 9 digits (design 01).
class _PhoneField extends StatelessWidget {
  const _PhoneField({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final style = AppText.bodyLarge.copyWith(fontWeight: FontWeight.w600);
    return Row(
      children: [
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(UzPhone.prefix, style: style),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 56,
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [UzPhoneInputFormatter()],
              style: style.copyWith(fontWeight: FontWeight.w400),
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration(
                hintText: hint,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: AppColors.tile,
                    width: 1.5,
                  ),
                ),
              ),
              onChanged: (_) => onChanged(),
            ),
          ),
        ),
      ],
    );
  }
}

class _LanguageSwitch extends StatelessWidget {
  const _LanguageSwitch({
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
    Widget option(AppLanguage language, String label) {
      final selected = language == current;
      return Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onPick(language);
          },
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: AppText.label.copyWith(
                    color: selected ? AppColors.text : AppColors.textMuted,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        option(AppLanguage.uz, uz),
        const SizedBox(width: 8),
        option(AppLanguage.ru, ru),
      ],
    );
  }
}
