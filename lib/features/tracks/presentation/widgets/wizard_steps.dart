import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_track.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_choice_row.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_segmented.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../../widgets/rl_text_field.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/outline_trace.dart';
import '../../application/track_filters.dart';
import '../../application/track_wizard_controller.dart';
import 'wizard_map.dart';

/// The words at the top of each step.
({String title, String subtitle}) wizardHeading(
  TrackWizardState state,
  AppStrings strings,
) {
  return switch (state.step) {
    TrackWizardStep.basics =>
      state.target is EditTrackWizard
          ? (
              title: strings.trackEditTrackTitle,
              subtitle: strings.trackEditTrackSubtitle,
            )
          : state.target.asksForTrack
          ? (
              title: strings.wizardBasicsTitle,
              subtitle: strings.wizardBasicsSubtitle,
            )
          : (
              title: strings.wizardLayoutBasicsTitle,
              subtitle: strings.wizardLayoutBasicsSubtitle,
            ),
    TrackWizardStep.outline => (
      title: strings.wizardOutlineTitle,
      subtitle: strings.wizardOutlineSubtitle,
    ),
    TrackWizardStep.drive => (
      title: strings.wizardDriveTitle,
      subtitle: strings.wizardDriveSubtitle,
    ),
    TrackWizardStep.draw => (
      title: strings.wizardDrawTitle,
      subtitle: strings.wizardDrawSubtitle,
    ),
    TrackWizardStep.start => (
      title: state.isCircuit
          ? strings.wizardStartTitle
          : strings.wizardStartTitleRoad,
      subtitle: strings.wizardStartSubtitle,
    ),
    TrackWizardStep.sectors => (
      title: strings.wizardSectorsTitle,
      subtitle: strings.wizardSectorsSubtitle,
    ),
    TrackWizardStep.review => (
      title: strings.wizardReviewTitle,
      subtitle: strings.wizardReviewSubtitle,
    ),
  };
}

/// Clockwise or anticlockwise, for a circuit with an outline.
String? directionLabel(TrackWizardState state, AppStrings strings) {
  final OutlineTrace? outline = state.outline;
  if (outline == null || !state.isCircuit) return null;
  return outline.isClockwise
      ? strings.wizardClockwise
      : strings.wizardAnticlockwise;
}

String vehicleLabel(List<TrackType> types, AppStrings strings) {
  if (types.contains(TrackType.car) && types.contains(TrackType.kart)) {
    return strings.wizardVehicleBoth;
  }
  if (types.isEmpty) return strings.wizardVehicleNone;
  return types.first.label(strings);
}

/// The body of whichever step [state] is on.
class WizardStepBody extends StatelessWidget {
  const WizardStepBody({
    required this.state,
    required this.controller,
    this.trackName,
    this.layoutName,
    super.key,
  });

  final TrackWizardState state;
  final TrackWizardController controller;
  final TextEditingController? trackName;
  final TextEditingController? layoutName;

  @override
  Widget build(BuildContext context) {
    return switch (state.step) {
      TrackWizardStep.basics => _Basics(
        state: state,
        controller: controller,
        trackName: trackName!,
        layoutName: layoutName,
      ),
      TrackWizardStep.outline => _OutlineChoice(
        state: state,
        controller: controller,
      ),
      TrackWizardStep.drive => _Drive(state: state),
      TrackWizardStep.draw => _Draw(state: state, controller: controller),
      TrackWizardStep.start => _Start(state: state, controller: controller),
      TrackWizardStep.sectors => _Sectors(state: state, controller: controller),
      TrackWizardStep.review => _Review(state: state),
    };
  }
}

// ── 1 · Basics ──────────────────────────────────────────────────────────────

class _Basics extends StatelessWidget {
  const _Basics({
    required this.state,
    required this.controller,
    required this.trackName,
    required this.layoutName,
  });

  final TrackWizardState state;
  final TrackWizardController controller;
  final TextEditingController trackName;
  final TextEditingController? layoutName;

  Future<void> _pickVehicle(BuildContext context) async {
    final AppStrings strings = context.strings;
    final List<List<TrackType>> options = <List<TrackType>>[
      const <TrackType>[TrackType.car],
      const <TrackType>[TrackType.kart],
      const <TrackType>[TrackType.car, TrackType.kart],
    ];
    final List<TrackType>? picked = await showRlSheet<List<TrackType>>(
      context: context,
      builder: (BuildContext sheet) => RlSheet(
        title: strings.wizardVehicle,
        children: <Widget>[
          RlGroup(
            children: <Widget>[
              for (final List<TrackType> option in options)
                RlChoiceRow(
                  label: vehicleLabel(option, strings),
                  selected:
                      vehicleLabel(state.types, strings) ==
                      vehicleLabel(option, strings),
                  onTap: () => Navigator.of(sheet).pop(option),
                ),
            ],
          ),
        ],
      ),
    );
    if (picked != null) controller.setTypes(picked);
  }

  Future<void> _pickShape(BuildContext context) async {
    final AppStrings strings = context.strings;
    final TrackShape? picked = await showRlSheet<TrackShape>(
      context: context,
      builder: (BuildContext sheet) => RlSheet(
        title: strings.wizardShape,
        children: <Widget>[
          RlGroup(
            children: <Widget>[
              RlChoiceRow(
                label: strings.wizardShapeCircuit,
                subtitle: strings.wizardShapeCircuitDetail,
                selected: state.shape == TrackShape.circuit,
                onTap: () => Navigator.of(sheet).pop(TrackShape.circuit),
              ),
              RlChoiceRow(
                label: strings.wizardShapeRoad,
                subtitle: strings.wizardShapeRoadDetail,
                selected: state.shape == TrackShape.pointToPoint,
                onTap: () => Navigator.of(sheet).pop(TrackShape.pointToPoint),
              ),
            ],
          ),
        ],
      ),
    );
    if (picked != null) controller.setShape(picked);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (state.target.asksForTrack) ...<Widget>[
          RlTextField(
            label: strings.wizardTrackName,
            controller: trackName,
            textInputAction: TextInputAction.next,
            onChanged: controller.setTrackName,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (state.target.asksForLayout) ...<Widget>[
          RlTextField(
            label: strings.wizardLayoutName,
            hint: strings.wizardLayoutNameHint,
            controller: layoutName!,
            textInputAction: TextInputAction.done,
            onChanged: controller.setLayoutName,
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
        RlGroup(
          children: <Widget>[
            if (state.target.asksForTrack)
              RlListRow(
                label: strings.wizardVehicle,
                value: vehicleLabel(state.types, strings),
                onTap: () => _pickVehicle(context),
              ),
            if (state.target.asksForLayout)
              RlListRow(
                label: strings.wizardShape,
                value: state.isCircuit
                    ? strings.wizardShapeCircuit
                    : strings.wizardShapeRoad,
                onTap: () => _pickShape(context),
              ),
          ],
        ),
      ],
    );
  }
}

// ── 2 · Outline ─────────────────────────────────────────────────────────────

class _OutlineChoice extends StatelessWidget {
  const _OutlineChoice({required this.state, required this.controller});

  final TrackWizardState state;
  final TrackWizardController controller;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _MethodCard(
          glyph: RlGlyphs.stopwatch,
          title: strings.wizardDriveOption,
          badge: strings.wizardDriveBadge,
          body: strings.wizardDriveOptionBody,
          selected: state.method == OutlineMethod.driven,
          onTap: () => controller.chooseMethod(OutlineMethod.driven),
        ),
        const SizedBox(height: AppSpacing.md),
        _MethodCard(
          glyph: RlGlyphs.pencil,
          title: strings.wizardDrawOption,
          body: strings.wizardDrawOptionBody,
          selected: state.method == OutlineMethod.drawn,
          onTap: () => controller.chooseMethod(OutlineMethod.drawn),
        ),
      ],
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.glyph,
    required this.title,
    required this.body,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final RlGlyphs glyph;
  final String title;
  final String body;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      semanticLabel: title,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xxl)),
          border: Border.all(
            color: selected ? palette.accent : palette.surface,
            width: 1.5,
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: palette.quietFill,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.lg),
                ),
              ),
              alignment: Alignment.center,
              child: RlGlyph(glyph, size: 22, color: palette.accent),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(title, style: context.typography.titleMedium),
                      if (badge != null) _Badge(label: badge!),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    body,
                    style: context.typography.bodyMedium?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            RlGlyph(RlGlyphs.chevronRight, size: 16, color: palette.inkMuted),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.accentWash,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        child: Text(
          label,
          style: context.typography.labelSmall?.copyWith(
            color: palette.accent,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

// ── 2a · Drive a lap ────────────────────────────────────────────────────────

class _Drive extends ConsumerWidget {
  const _Drive({required this.state});

  final TrackWizardState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final bool hasFix = state.trace.isNotEmpty;
    final Distance driven = Distance.fromMetres(
      TrackWizardController.tracedMetres(state.trace),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FramedWizardMap(state: state),
        const SizedBox(height: AppSpacing.md),
        _Panel(
          child: Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: hasFix ? palette.danger : palette.inkMuted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  hasFix
                      ? strings.wizardDriveTracing
                      : strings.wizardDriveWaiting,
                  style: context.typography.titleMedium,
                ),
              ),
              Text(
                driven.lengthLabel(units, strings),
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _Hint(
          text: state.isCircuit
              ? strings.wizardDriveHint
              : strings.wizardDriveHintRoad,
        ),
      ],
    );
  }
}

// ── 2b · Draw on the map ────────────────────────────────────────────────────

class _Draw extends StatelessWidget {
  const _Draw({required this.state, required this.controller});

  final TrackWizardState state;
  final TrackWizardController controller;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FramedWizardMap(
          state: state,
          onTap: (point, _) => controller.addTap(point),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: _ToolButton(
                glyph: RlGlyphs.undo,
                label: strings.wizardDrawUndo,
                onPressed: state.taps.isEmpty ? null : controller.undoTap,
              ),
            ),
            if (state.isCircuit) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _ToolButton(
                  glyph: RlGlyphs.ring,
                  label: strings.wizardDrawClose,
                  onPressed: state.taps.length < 3 || state.loopClosed
                      ? null
                      : controller.closeLoop,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _Hint(text: strings.wizardDrawHint),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.glyph,
    required this.label,
    required this.onPressed,
  });

  final RlGlyphs glyph;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool enabled = onPressed != null;
    final Color ink = enabled ? palette.ink : palette.inkFaint;
    return RlPressable(
      onPressed: onPressed,
      semanticLabel: label,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            RlGlyph(glyph, size: 18, color: ink),
            const SizedBox(width: AppSpacing.sm),
            Text(
              label,
              style: context.typography.titleSmall?.copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 3 · Start/finish ────────────────────────────────────────────────────────

class _Start extends StatelessWidget {
  const _Start({required this.state, required this.controller});

  final TrackWizardState state;
  final TrackWizardController controller;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String? direction = directionLabel(state, strings);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FramedWizardMap(
          state: state,
          onTap: (point, tolerance) =>
              controller.tapOutline(point, toleranceMetres: tolerance),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!state.isCircuit) ...<Widget>[
          RlSegmented(
            segments: <RlSegment>[
              RlSegment(label: strings.wizardPlaceStart),
              RlSegment(label: strings.wizardPlaceFinish),
            ],
            selectedIndex: state.placingFinish ? 1 : 0,
            onSelected: (int i) => controller.placeFinishNext(i == 1),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _Panel(
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      strings.wizardDirection,
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkMuted,
                      ),
                    ),
                    Text(
                      direction ??
                          (state.start == null
                              ? strings.wizardTapHere
                              : strings.wizardShapeRoad),
                      style: context.typography.titleMedium,
                    ),
                  ],
                ),
              ),
              _ToolChip(
                glyph: RlGlyphs.refresh,
                label: strings.wizardReverse,
                onPressed: state.outline == null ? null : controller.reverse,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ToolChip extends StatelessWidget {
  const _ToolChip({
    required this.glyph,
    required this.label,
    required this.onPressed,
  });

  final RlGlyphs glyph;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: onPressed,
      semanticLabel: label,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: palette.quietFill,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            RlGlyph(glyph, size: 16, color: palette.ink),
            const SizedBox(width: AppSpacing.xs),
            Text(label, style: context.typography.titleSmall),
          ],
        ),
      ),
    );
  }
}

// ── 4 · Sectors ─────────────────────────────────────────────────────────────

class _Sectors extends ConsumerWidget {
  const _Sectors({required this.state, required this.controller});

  final TrackWizardState state;
  final TrackWizardController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final List<double> lengths = _sectorLengths(state);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FramedWizardMap(
          state: state,
          onTap: (point, tolerance) =>
              controller.tapOutline(point, toleranceMetres: tolerance),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  for (int i = 0; i < lengths.length; i++)
                    _SectorChip(
                      label: strings.wizardSectorLabel(i + 1),
                      length: Distance.fromMetres(
                        lengths[i],
                      ).lengthLabel(units, strings),
                      tone: palette.sectorTone(i),
                    ),
                ],
              ),
            ),
            if (state.splits.isNotEmpty)
              RlButton(
                label: strings.wizardSectorsClear,
                variant: RlButtonVariant.quiet,
                size: RlButtonSize.compact,
                expand: false,
                onPressed: controller.clearSplits,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _Hint(text: strings.wizardSectorsHint),
      ],
    );
  }

  static List<double> _sectorLengths(TrackWizardState state) {
    final OutlineTrace? outline = state.outline;
    final double? start = state.start;
    final double? lap = state.lapLength;
    if (outline == null || start == null || lap == null) {
      return const <double>[];
    }
    final List<double> cuts = <double>[
      0,
      for (final double s in state.splits) outline.forward(start, s),
      lap,
    ];
    return <double>[
      for (int i = 0; i + 1 < cuts.length; i++) cuts[i + 1] - cuts[i],
    ];
  }
}

class _SectorChip extends StatelessWidget {
  const _SectorChip({
    required this.label,
    required this.length,
    required this.tone,
  });

  final String label;
  final String length;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(label, style: context.typography.titleSmall),
          const SizedBox(width: AppSpacing.sm),
          Text(
            length,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

// ── 5 · Review ──────────────────────────────────────────────────────────────

class _Review extends ConsumerWidget {
  const _Review({required this.state});

  final TrackWizardState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final double? lap = state.lapLength;
    final String layout = state.layoutName.trim().isEmpty
        ? strings.wizardLayoutNameHint
        : state.layoutName.trim();
    final String? direction = directionLabel(state, strings);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FramedWizardMap(state: state, height: 260),
        const SizedBox(height: AppSpacing.md),
        RlGroup(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          state.trackName,
                          style: context.typography.titleMedium,
                        ),
                        Text(
                          state.isCircuit
                              ? strings.wizardReviewCircuit(layout)
                              : strings.wizardReviewRoad(layout),
                          style: context.typography.bodySmall?.copyWith(
                            color: palette.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    vehicleLabel(state.types, strings),
                    style: context.typography.bodyMedium?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            _InfoRow(
              label: strings.wizardReviewLength,
              value: lap == null
                  ? '—'
                  : Distance.fromMetres(lap).lengthLabel(units, strings),
            ),
            _InfoRow(
              label: strings.wizardReviewSectors,
              value: '${state.sectorCount}',
            ),
            if (direction != null)
              _InfoRow(label: strings.wizardReviewDirection, value: direction),
          ],
        ),
      ],
    );
  }
}

// ── Shared bits ─────────────────────────────────────────────────────────────

/// A fact in a group: label and value, nothing to tap.
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.lg,
      ),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: context.typography.titleMedium)),
          Text(
            value,
            style: context.typography.bodyLarge?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: child,
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      child: Text(
        text,
        style: context.typography.bodySmall?.copyWith(
          color: context.palette.inkMuted,
        ),
      ),
    );
  }
}
