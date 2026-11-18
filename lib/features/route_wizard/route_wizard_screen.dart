import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/l10n/app_language.dart';
import '../../core/text/stop_phrase.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/time/date_text.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/clock_picker.dart';
import '../../core/widgets/dashed_box.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_label.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/widgets/text_link_button.dart';
import '../../core/widgets/value_stepper.dart';
import '../../core/widgets/wizard_top_bar.dart';
import '../../domain/model/bus_route.dart';
import '../../domain/model/route_validation.dart';
import '../../domain/model/stop.dart';
import '../../domain/time/tashkent.dart';
import '../../l10n/generated/app_localizations.dart';
import 'route_draft.dart';
import 'route_wizard_controller.dart';
import 'stop_map/stop_map.dart';
import 'wizard_summary.dart';

/// 05 → 06 → 07: add a route, or edit one ([routeId] > 0).
class RouteWizardScreen extends ConsumerWidget {
  const RouteWizardScreen({super.key, this.routeId = 0});

  final int routeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(routeWizardProvider(routeId));
    return switch (draft) {
      AsyncData(:final value) => _Wizard(routeId: routeId, draft: value),
      AsyncError() => Scaffold(
        body: SafeArea(
          child: WizardTopBar(
            caption: '',
            title: AppLocalizations.of(context).editRouteTitle,
            onBack: () => context.pop(),
          ),
        ),
      ),
      _ => const Scaffold(body: SizedBox.shrink()),
    };
  }
}

class _Wizard extends ConsumerWidget {
  const _Wizard({required this.routeId, required this.draft});

  final int routeId;
  final RouteDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = ref.read(routeWizardProvider(routeId).notifier);
    final now = ref.read(clockProvider).now();
    final titles = [l10n.stepStopTitle, l10n.stepWalkTitle, l10n.stepTimeTitle];
    final heading = draft.isNew ? l10n.newRouteTitle : l10n.editRouteTitle;

    void back() {
      if (!c.back()) context.pop();
    }

    Future<void> save() async {
      final id = await c.save();
      if (id != null && context.mounted) context.pop(id);
    }

    final (label, action) = switch (draft.step) {
      0 => (l10n.next, draft.stopStepDone ? c.next : null),
      1 => (l10n.next, c.next),
      _ => (l10n.save, draft.canSave(now) ? save : null),
    };

    return PopScope(
      canPop: draft.step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) c.back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              WizardTopBar(
                caption: '$heading · ${draft.step + 1} / 3',
                title: titles[draft.step],
                onBack: back,
              ),
              Expanded(
                child: switch (draft.step) {
                  0 => _StopStep(routeId: routeId, draft: draft),
                  1 => _WalkStep(routeId: routeId, draft: draft),
                  _ => _TimeStep(routeId: routeId, draft: draft),
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: PrimaryButton(label: label, onPressed: action),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Step 1: stop and bus (design 05) ─────────────────────────────────────

class _StopStep extends ConsumerStatefulWidget {
  const _StopStep({required this.routeId, required this.draft});

  final int routeId;
  final RouteDraft draft;

  @override
  ConsumerState<_StopStep> createState() => _StopStepState();
}

class _StopStepState extends ConsumerState<_StopStep> {
  late final _name = TextEditingController(text: widget.draft.name);
  late final _stop = TextEditingController(text: widget.draft.stopName);
  late final _bus = TextEditingController(text: widget.draft.busNumber);
  final _query = TextEditingController();
  late bool _otherBus =
      widget.draft.busNumber.isNotEmpty &&
      !widget.draft.stopBuses.contains(widget.draft.busNumber);

  // Editing starts without the map, so changing only the time never loads
  // MapKit (docs/SPEC.md §7); "Boshqa bekat" opens it.
  late bool _mapWanted = widget.draft.isNew;

  // The map layout (docs/SPEC.md §7): search over the map, the chosen stop
  // in a panel at the bottom whose height the map keeps clear.
  final _searchFocus = FocusNode();
  final _panelKey = GlobalKey();
  double _panelHeight = 0;
  Stop? _picked;

  RouteWizardController get _c =>
      ref.read(routeWizardProvider(widget.routeId).notifier);

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_name, _stop, _bus, _query]) {
      c.dispose();
    }
    _searchFocus.dispose();
    super.dispose();
  }

  /// "Boshqa bekat": opens the map when this build has one (the stop stays
  /// chosen there); otherwise back to the search list.
  void _changeStop() {
    final hasMap =
        ref.read(stopMapBuilderProvider) != null &&
        (ref.read(stopsAvailableProvider).value ?? false);
    if (hasMap && !_mapWanted) {
      if (widget.draft.freeText) _c.clearStop();
      setState(() => _mapWanted = true);
      return;
    }
    _c.clearStop();
  }

  void _pick(Stop stop, AppLanguage language) {
    _c.pickStop(stop, language.name);
    _query.clear();
    _searchFocus.unfocus();
    setState(() {
      _picked = stop;
      _otherBus = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = widget.draft;
    final language = ref.watch(appSettingsProvider.select((s) => s.language));
    final chosen = d.stopName.isNotEmpty && !d.freeText;
    final buildMap = ref.watch(stopMapBuilderProvider);
    final hasStops = ref.watch(stopsAvailableProvider).value ?? false;
    if (buildMap != null && hasStops && !d.freeText && _mapWanted) {
      return _mapStep(buildMap, d, l10n, language);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        ..._nameField(d, l10n),
        const SizedBox(height: 18),
        if (chosen)
          ..._chosenStop(d, l10n)
        else if (d.freeText)
          ..._typedStop(d, l10n)
        else
          ..._search(l10n, language),
      ],
    );
  }

  List<Widget> _search(AppLocalizations l10n, AppLanguage language) {
    final query = _query.text.trim();
    final results = query.isEmpty
        ? null
        : ref.watch(stopSearchProvider(query)).value;
    final available = ref.watch(stopsAvailableProvider).value ?? true;
    return [
      _searchField(l10n),
      const SizedBox(height: 10),
      if (!available)
        Text(l10n.stopsNotReady, style: AppText.cardBody)
      else if (results != null && results.isEmpty)
        Text(l10n.stopNotFound, style: AppText.cardBody),
      if (results != null && results.isNotEmpty) ...[
        for (final stop in results)
          _StopRow(
            stop: stop,
            language: language,
            towards: l10n.stopTowards,
            onTap: () {
              _c.pickStop(stop, language.name);
              _query.clear();
            },
          ),
        const SizedBox(height: 6),
        Text(l10n.osmCredit, style: AppText.cardBody.copyWith(fontSize: 12)),
      ],
      const SizedBox(height: 8),
      TextLinkButton(
        label: l10n.stopNotListed,
        color: AppColors.tile,
        onPressed: _c.useFreeText,
      ),
    ];
  }

  List<Widget> _chosenStop(RouteDraft d, AppLocalizations l10n) => [
    SurfaceCard(
      radius: 20,
      child: Row(
        children: [
          const AppIcon(AppIcons.pin, color: AppColors.tile),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.stopName, style: AppText.cardTitle),
                if (d.stopTowards case final towards?)
                  Text(l10n.stopTowards(towards), style: AppText.cardBody),
              ],
            ),
          ),
          TextButton(
            onPressed: _changeStop,
            style: TextButton.styleFrom(foregroundColor: AppColors.tile),
            child: Text(l10n.stopChange),
          ),
        ],
      ),
    ),
    const SizedBox(height: 18),
    ..._busChoice(d, l10n),
  ];

  List<Widget> _busChoice(RouteDraft d, AppLocalizations l10n) => [
    Text(
      l10n.busesAtStop(stopForPhrase(l10n, d.stopName)),
      style: AppText.label,
    ),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final bus in d.stopBuses)
          AppChip(
            label: bus,
            numeric: true,
            selected: !_otherBus && d.busNumber == bus,
            onTap: () {
              setState(() => _otherBus = false);
              _bus.text = bus;
              _c.setBus(bus);
            },
          ),
        AppChip(
          label: l10n.busOther,
          selected: _otherBus,
          onTap: () {
            setState(() => _otherBus = true);
            _bus.clear();
            _c.setBus('');
          },
        ),
      ],
    ),
    if (_otherBus) ...[const SizedBox(height: 12), _busField(l10n)],
    if (d.patternChoices.length > 1) ...[
      const SizedBox(height: 14),
      Text(l10n.whichDirection, style: AppText.label),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in d.patternChoices)
            AppChip(
              label: l10n.stopTowards(p.to(l10n.localeName)),
              selected: d.patternId == p.id,
              onTap: () => _c.setPattern(p.id),
            ),
        ],
      ),
    ],
    if (d.busNumber.trim().isNotEmpty) ...[
      const SizedBox(height: 10),
      Text.rich(
        TextSpan(
          text: '${l10n.chosenLabel} ',
          style: AppText.cardBody,
          children: [
            TextSpan(
              text: l10n.busName(d.busNumber.trim()),
              style: AppText.cardBody.copyWith(
                color: AppColors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ],
  ];

  List<Widget> _nameField(RouteDraft d, AppLocalizations l10n) => [
    Text(l10n.routeNameLabel, style: AppText.label),
    const SizedBox(height: 6),
    TextField(
      controller: _name,
      style: AppText.cardTitle,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        hintText: l10n.routeNameHint,
        errorText: d.name.trim().runes.length > RouteLimits.nameMaxLength
            ? l10n.problemNameLong
            : null,
      ),
      onChanged: _c.setName,
    ),
  ];

  Widget _searchField(AppLocalizations l10n) => TextField(
    controller: _query,
    focusNode: _searchFocus,
    autofocus: false,
    style: AppText.bodyMedium.copyWith(color: AppColors.onLight),
    cursorColor: AppColors.onLight,
    decoration: InputDecoration(
      hintText: l10n.stopSearchHint,
      hintStyle: AppText.bodyMedium.copyWith(color: AppColors.textMuted),
      fillColor: AppColors.text,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.signal, width: 2),
      ),
      prefixIcon: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: AppIcon(AppIcons.pin, size: 20, color: AppColors.onLight),
      ),
    ),
    onChanged: (_) => setState(() {}),
  );

  /// The search field and its margins, which the map keeps clear.
  static const _searchTop = 8.0 + 56 + 8;

  Widget _mapStep(
    StopMapBuilder buildMap,
    RouteDraft d,
    AppLocalizations l10n,
    AppLanguage language,
  ) {
    final stopId = d.stopId;
    final chosen = stopId == null
        ? null
        : _picked?.id == stopId
        ? _picked
        : ref.watch(stopByIdProvider(stopId)).value;
    final query = _query.text.trim();
    final searching = query.isNotEmpty || _searchFocus.hasFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePanel());
    return Stack(
      children: [
        Positioned.fill(
          child: buildMap(
            StopMapProps(
              chosen: chosen,
              night: ref.watch(appSettingsProvider.select((s) => s.mapNight)),
              top: _searchTop,
              bottom: searching ? 0 : _panelHeight,
              onPick: (stop) => _pick(stop, language),
              onNightChanged: ref
                  .read(appSettingsProvider.notifier)
                  .setMapNight,
            ),
          ),
        ),
        Positioned(
          top: 8,
          left: 16,
          right: 16,
          bottom: query.isEmpty ? null : 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // A shadow keeps the light field apart from a day map.
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: _searchField(l10n),
              ),
              if (query.isNotEmpty)
                Flexible(child: _mapResults(l10n, language, query)),
            ],
          ),
        ),
        if (!searching)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            // Re-measured on every size change, the animation frames too.
            child: NotificationListener<SizeChangedLayoutNotification>(
              onNotification: (_) {
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _measurePanel(),
                );
                return true;
              },
              child: SizeChangedLayoutNotifier(
                child: KeyedSubtree(key: _panelKey, child: _panel(d, l10n)),
              ),
            ),
          ),
      ],
    );
  }

  void _measurePanel() {
    if (!mounted) return;
    final height = _panelKey.currentContext?.size?.height ?? 0;
    if ((height - _panelHeight).abs() > 0.5) {
      setState(() => _panelHeight = height);
    }
  }

  Widget _mapResults(
    AppLocalizations l10n,
    AppLanguage language,
    String query,
  ) {
    final results = ref.watch(stopSearchProvider(query)).value;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: switch (results) {
        null => const SizedBox(height: 56),
        [] => Padding(
          padding: const EdgeInsets.all(16),
          child: Text(l10n.stopNotFound, style: AppText.cardBody),
        ),
        _ => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          children: [
            for (final stop in results)
              _StopRow(
                stop: stop,
                language: language,
                towards: l10n.stopTowards,
                onTap: () => _pick(stop, language),
              ),
            const SizedBox(height: 6),
            Text(
              l10n.osmCredit,
              style: AppText.cardBody.copyWith(fontSize: 12),
            ),
          ],
        ),
      },
    );
  }

  /// The bottom panel: a hint until a stop is picked; then the stop, its
  /// buses and the route name.
  Widget _panel(RouteDraft d, AppLocalizations l10n) {
    final chosen = d.stopName.isNotEmpty;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.5,
      ),
      decoration: const BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: chosen
                ? [
                    Row(
                      children: [
                        const AppIcon(AppIcons.pin, color: AppColors.tile),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.stopName, style: AppText.cardTitle),
                              if (d.stopTowards case final towards?)
                                Text(
                                  l10n.stopTowards(towards),
                                  style: AppText.cardBody,
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.stopChange,
                          onPressed: () {
                            setState(() => _picked = null);
                            _c.clearStop();
                          },
                          icon: const AppIcon(
                            AppIcons.close,
                            size: 20,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ..._busChoice(d, l10n),
                    const SizedBox(height: 16),
                    ..._nameField(d, l10n),
                  ]
                : [
                    Text(l10n.mapHint, style: AppText.cardBody),
                    const SizedBox(height: 4),
                    TextLinkButton(
                      label: l10n.stopNotListed,
                      color: AppColors.tile,
                      onPressed: _c.useFreeText,
                    ),
                  ],
          ),
        ),
      ),
    );
  }

  List<Widget> _typedStop(RouteDraft d, AppLocalizations l10n) => [
    Text(l10n.stopNameLabel, style: AppText.label),
    const SizedBox(height: 6),
    TextField(
      controller: _stop,
      style: AppText.cardTitle,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(hintText: l10n.stopNameHint),
      onChanged: _c.setStopName,
    ),
    const SizedBox(height: 14),
    _busField(l10n),
    const SizedBox(height: 8),
    if (ref.watch(stopsAvailableProvider).value ?? false)
      TextLinkButton(
        label: l10n.stopChange,
        color: AppColors.tile,
        onPressed: _changeStop,
      ),
  ];

  Widget _busField(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(l10n.busNumberLabel, style: AppText.label),
      const SizedBox(height: 6),
      TextField(
        controller: _bus,
        style: AppText.badge.copyWith(fontSize: 18),
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(hintText: l10n.busNumberHint),
        onChanged: _c.setBus,
      ),
    ],
  );
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.stop,
    required this.language,
    required this.towards,
    required this.onTap,
  });

  final Stop stop;
  final AppLanguage language;
  final String Function(String place) towards;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final direction = stop.towards(language.name);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(stop.name(language.name), style: AppText.cardTitle),
                  if (direction != null)
                    Text(towards(direction), style: AppText.cardBody),
                ],
              ),
            ),
            Text(
              stop.buses.take(4).join(' · '),
              style: AppText.badge.copyWith(
                fontSize: 13,
                color: AppColors.tile,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Step 2: walking time (design 06) ─────────────────────────────────────

class _WalkStep extends ConsumerWidget {
  const _WalkStep({required this.routeId, required this.draft});

  final int routeId;
  final RouteDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = ref.read(routeWizardProvider(routeId).notifier);
    final d = draft;
    final busTime = d.busTime ?? 8 * 60 + 20;
    final leave = busTime - d.walkMin - d.bufferMin;

    Widget small(
      String label,
      int value,
      int min,
      int max,
      int step,
      void Function(int) set,
    ) {
      return Expanded(
        child: SurfaceCard(
          radius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.cardBody.copyWith(fontSize: 13)),
              const SizedBox(height: 10),
              ValueStepper(
                value: '$value',
                unit: l10n.minShort,
                minusLabel: '${l10n.decrease}: $label',
                plusLabel: '${l10n.increase}: $label',
                onMinus: value > min ? () => set(value - step) : null,
                onPlus: value < max ? () => set(value + step) : null,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        SurfaceCard(
          radius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text(
                l10n.walkQuestion(stopForPhrase(l10n, d.stopName)),
                textAlign: TextAlign.center,
                style: AppText.bodyMedium.copyWith(color: AppColors.textMuted),
              ),
              const SizedBox(height: 10),
              ValueStepper(
                big: true,
                value: '${d.walkMin}',
                unit: l10n.minutesWord,
                minusLabel: l10n.decrease,
                plusLabel: l10n.increase,
                onMinus: d.walkMin > RouteLimits.walkMin
                    ? () => c.setWalk(d.walkMin - 1)
                    : null,
                onPlus: d.walkMin < RouteLimits.walkMax
                    ? () => c.setWalk(d.walkMin + 1)
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            small(
              l10n.bufferLabel,
              d.bufferMin,
              RouteLimits.bufferMin,
              RouteLimits.bufferMax,
              1,
              c.setBuffer,
            ),
            const SizedBox(width: 10),
            small(
              l10n.leadLabel,
              d.leadMin,
              RouteLimits.leadMin,
              RouteLimits.leadMax,
              RouteLimits.leadStep,
              c.setLead,
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionLabel(
          l10n.previewTitle(
            d.busNumber.trim().isEmpty ? '51' : d.busNumber.trim(),
            clockFromMinutes(busTime),
          ),
        ),
        Row(
          children: [
            _PreviewBox(
              label: l10n.previewRemind,
              time: clockFromMinutes(leave - d.leadMin),
              kind: _PreviewKind.remind,
            ),
            const SizedBox(width: 6),
            _PreviewBox(
              label: l10n.previewLeave,
              time: clockFromMinutes(leave),
              kind: _PreviewKind.leave,
            ),
            const SizedBox(width: 6),
            _PreviewBox(
              label: l10n.previewBus,
              time: clockFromMinutes(busTime),
              kind: _PreviewKind.bus,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          l10n.previewFormula,
          style: AppText.cardBody.copyWith(fontSize: 13),
        ),
      ],
    );
  }
}

enum _PreviewKind { remind, leave, bus }

/// Eslatma (`tile` outline) → Chiqish (`signal`) → Avtobus (`surface`).
class _PreviewBox extends StatelessWidget {
  const _PreviewBox({
    required this.label,
    required this.time,
    required this.kind,
  });

  final String label;
  final String time;
  final _PreviewKind kind;

  @override
  Widget build(BuildContext context) {
    final (fill, border, labelColor, timeColor) = switch (kind) {
      _PreviewKind.remind => (
        null,
        Border.all(color: AppColors.tile, width: 1.5),
        AppColors.textMuted,
        AppColors.tile,
      ),
      _PreviewKind.leave => (
        AppColors.signal,
        null,
        AppColors.onLight,
        AppColors.onLight,
      ),
      _PreviewKind.bus => (
        AppColors.surface,
        Border.all(color: AppColors.border),
        AppColors.textMuted,
        AppColors.text,
      ),
    };
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: fill,
          border: border,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppText.label.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: labelColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              time,
              style: AppText.badge.copyWith(fontSize: 17, color: timeColor),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Step 3: time and repeat (design 07) ──────────────────────────────────

class _TimeStep extends ConsumerWidget {
  const _TimeStep({required this.routeId, required this.draft});

  final int routeId;
  final RouteDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = ref.read(routeWizardProvider(routeId).notifier);
    final language = ref.watch(appSettingsProvider.select((s) => s.language));
    final d = draft;
    final now = ref.read(clockProvider).now();
    final today = Tashkent.dateOf(now);
    final modes = [
      (TripRepeat.once, l10n.modeOnce, l10n.modeOnceHint),
      (TripRepeat.daily, l10n.modeDaily, l10n.modeDailyHint),
      (TripRepeat.weekdays, l10n.modeWeekdays, l10n.modeWeekdaysHint),
      (TripRepeat.custom, l10n.modeCustom, l10n.modeCustomHint),
    ];

    Future<void> pickTime() async {
      final minutes = await showClockPicker(
        context,
        title: l10n.busTimeTitle,
        doneLabel: l10n.done,
        initialMinutes: d.busTime,
      );
      if (minutes != null) c.setBusTime(minutes);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        Text(l10n.whenQuestion, style: AppText.label),
        const SizedBox(height: 10),
        for (var row = 0; row < 2; row++) ...[
          if (row > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var col = 0; col < 2; col++) ...[
                if (col > 0) const SizedBox(width: 8),
                Expanded(
                  child: _ModePill(
                    label: modes[row * 2 + col].$2,
                    hint: modes[row * 2 + col].$3,
                    selected: d.mode == modes[row * 2 + col].$1,
                    onTap: () => c.setMode(modes[row * 2 + col].$1),
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 18),
        if (d.mode == TripRepeat.once) ...[
          Text(l10n.dateLabel, style: AppText.label),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _DayBox(
                    height: 60,
                    selected: d.onceDate == today.addDays(i),
                    onTap: () => c.setOnceDate(today.addDays(i)),
                    top: i == 0
                        ? l10n.today
                        : weekdayShort(today.addDays(i).weekday, language),
                    main: '${today.addDays(i).day}',
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.onceArchiveNote,
            style: AppText.cardBody.copyWith(fontSize: 13),
          ),
        ] else ...[
          Text(l10n.weekdaysLabel, style: AppText.label),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var day = 1; day <= 7; day++) ...[
                if (day > 1) const SizedBox(width: 6),
                Expanded(
                  child: _DayBox(
                    height: 48,
                    selected: d.recurrence.days.contains(day),
                    onTap: () => c.toggleDay(day),
                    main: weekdayShort(day, language),
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 18),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TimeModeToggle(
                bus: l10n.timeModeBus,
                arrive: l10n.timeModeArrive,
                soon: l10n.soon,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.busAtStop(d.busNumber.trim(), d.stopName.trim()),
                          style: AppText.cardBody.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        // No time yet: ghost digits. "--:--" looked broken
                        // in Unbounded, whose dashes and colon sit at
                        // different heights.
                        if (d.busTime case final time?)
                          Text(
                            clockFromMinutes(time),
                            style: AppText.timeBig.copyWith(
                              letterSpacing: -1.5,
                            ),
                          )
                        else
                          ExcludeSemantics(
                            child: Text(
                              '00:00',
                              style: AppText.timeBig.copyWith(
                                letterSpacing: -1.5,
                                color: AppColors.border,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _OutlineButton(
                    label: d.busTime == null ? l10n.pickTime : l10n.change,
                    highlighted: d.busTime == null,
                    onPressed: pickTime,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SurfaceCard(
          radius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.intervalLabel,
                style: AppText.cardBody.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 10),
              ValueStepper(
                value: d.intervalMin == null
                    ? l10n.intervalUnknown
                    : '${d.intervalMin}',
                unit: d.intervalMin == null ? '' : l10n.minShort,
                minusLabel: '${l10n.decrease}: ${l10n.intervalLabel}',
                plusLabel: '${l10n.increase}: ${l10n.intervalLabel}',
                onMinus: switch (d.intervalMin) {
                  null => null,
                  RouteLimits.intervalMin => () => c.setInterval(null),
                  final m => () => c.setInterval(m - 5),
                },
                onPlus: switch (d.intervalMin) {
                  null => () => c.setInterval(RouteLimits.defaultIntervalMin),
                  final m when m < RouteLimits.intervalMax =>
                    () => c.setInterval(m + 5),
                  _ => null,
                },
              ),
              const SizedBox(height: 8),
              Text(
                l10n.intervalHint,
                style: AppText.cardBody.copyWith(fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        DashedBox(
          child: Row(
            children: [
              const AppIcon(
                AppIcons.bell,
                size: 22,
                strokeWidth: 2.2,
                color: AppColors.signal,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  wizardSummary(d, l10n, language, now),
                  style: AppText.bodyMedium.copyWith(fontSize: 14, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        if (d.problems(now).contains(RouteProblem.busNumberMissing) ||
            d.problems(now).contains(RouteProblem.stopMissing)) ...[
          const SizedBox(height: 10),
          Text(
            l10n.problemStop,
            style: AppText.cardBody.copyWith(color: AppColors.alert),
          ),
        ],
      ],
    );
  }
}

/// Design 07 mode pill: 64 high, label and hint; `signal` when selected.
class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.onLight : AppColors.text;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.signal : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: selected
              ? BorderSide.none
              : const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppText.bodyStrong.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: color.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A weekday chip (48) or a date chip (60, weekday over the day number);
/// `tile` when selected (design 07).
class _DayBox extends StatelessWidget {
  const _DayBox({
    required this.height,
    required this.selected,
    required this.onTap,
    required this.main,
    this.top,
  });

  final double height;
  final bool selected;
  final VoidCallback onTap;
  final String main;
  final String? top;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.onLight
        : (top == null ? AppColors.textMuted : AppColors.text);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.tile : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: selected
              ? BorderSide.none
              : const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: height,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (top != null)
                  Text(
                    top!,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: AppText.label.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      color: color.withValues(alpha: 0.8),
                    ),
                  ),
                Text(
                  main,
                  style: top == null
                      ? AppText.bodyStrong.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: color,
                        )
                      : AppText.badge.copyWith(fontSize: 15, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Avtobusga chiqaman" | "Yetib borishim kerak" (the second needs the ride
/// duration: shown, disabled, "tez orada").
class _TimeModeToggle extends StatelessWidget {
  const _TimeModeToggle({
    required this.bus,
    required this.arrive,
    required this.soon,
  });

  final String bus;
  final String arrive;
  final String soon;

  @override
  Widget build(BuildContext context) {
    // At least 40 high, taller when a label wraps on a narrow phone.
    Widget segment({required Widget child, Color? color}) => Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(11),
      ),
      child: child,
    );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: segment(
                color: AppColors.tile,
                child: Text(
                  bus,
                  textAlign: TextAlign.center,
                  style: AppText.label.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.onLight,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                enabled: false,
                child: segment(
                  child: Text.rich(
                    TextSpan(
                      text: arrive,
                      children: [
                        TextSpan(
                          text: '\n$soon',
                          style: AppText.label.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    style: AppText.label,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 44-high outlined button on `bg` (design 07 "Oʻzgartirish"); `signal`
/// border while the time is still to pick.
class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.label,
    required this.onPressed,
    this.highlighted = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: highlighted ? AppColors.signal : AppColors.border,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: AppText.bodyStrong.copyWith(fontSize: 14),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
