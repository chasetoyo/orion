import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/score_notes.dart';
import '../../application/sector_analysis.dart';
import 'sector_speed_chart.dart';

/// One sector: the time it cost, the change to make and the measurement behind
/// it. The speed chart and the split by phase open on a tap, so the advice can
/// be read without them. A sector on pace is only its name and that fact.
class SectorVerdictCard extends StatelessWidget {
  const SectorVerdictCard({
    required this.sector,
    required this.lapNumber,
    required this.referenceName,
    required this.isDerived,
    this.isBiggestLoss = false,
    super.key,
  });

  final SectorVerdict sector;

  /// The analysed lap.
  final int lapNumber;

  /// The lap the reference pass came from, as a driver would name it.
  final String referenceName;

  /// A third of the lap rather than a timing sector, and not called one.
  final bool isDerived;

  /// Marks the sector with the most time in it.
  final bool isBiggestLoss;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final PhaseVerdict? focus = sector.focus;
    final int number = sector.index + 1;
    final String place = isDerived
        ? strings.analysisPart(number)
        : strings.analysisSector(number);
    final bool isAhead = sector.deltaMs <= -SectorVerdict.onPaceMs;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(
                  isBiggestLoss ? strings.analysisBiggestLoss(place) : place,
                  style: context.typography.bodyMedium?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                focus == null && !isAhead
                    ? strings.analysisOnPace
                    : _seconds(strings, sector.deltaMs),
                style: AppTypography.numeric(
                  size: 18,
                  color: focus != null
                      ? palette.danger
                      : isAhead
                      ? palette.success
                      : palette.inkMuted,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (focus != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _action(strings, focus.tip),
              style: context.typography.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            _Evidence(phase: focus, referenceName: referenceName),
            const SizedBox(height: AppSpacing.sm),
            _SpeedData(
              sector: sector,
              focus: focus,
              lapNumber: lapNumber,
              referenceName: referenceName,
            ),
          ],
        ],
      ),
    );
  }

  static String _action(AppStrings strings, SectorTip tip) => switch (tip) {
    SectorTip.brakeHarder => strings.analysisTipBrakeHarder,
    SectorTip.brakeLater => strings.analysisTipBrakeLater,
    SectorTip.brakeLess => strings.analysisTipBrakeLess,
    SectorTip.carrySpeedIn => strings.analysisTipSpeedIn,
    SectorTip.carrySpeedMiddle => strings.analysisTipSpeedMiddle,
    SectorTip.smootherMiddle => strings.analysisTipSmootherMiddle,
    SectorTip.powerSooner || SectorTip.powerEarlier => strings.analysisTipPower,
  };
}

/// Why the tip was chosen: the two measurements side by side, or a sentence
/// when they match and the time went elsewhere.
class _Evidence extends ConsumerWidget {
  const _Evidence({required this.phase, required this.referenceName});

  final PhaseVerdict phase;
  final String referenceName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    String g(double value) => strings.cornerGForce(value.toStringAsFixed(2));
    String speed(double mph) => Speed.fromMph(mph).label(units, strings);

    return switch (phase.tip) {
      SectorTip.brakeHarder => _figures(strings.analysisYourBraking, g),
      SectorTip.carrySpeedMiddle => _figures(
        strings.analysisYourLowestSpeed,
        speed,
      ),
      SectorTip.powerSooner => _figures(strings.analysisYourExitSpeed, speed),
      SectorTip.brakeLater => _Sentence(strings.analysisWhyBrakeLater),
      SectorTip.brakeLess => _Sentence(strings.analysisWhyBrakeLess),
      SectorTip.carrySpeedIn => _Sentence(strings.analysisWhySpeedIn),
      SectorTip.smootherMiddle => _Sentence(strings.analysisWhySmootherMiddle),
      SectorTip.powerEarlier => _Sentence(strings.analysisWhyPowerEarlier),
    };
  }

  Widget _figures(String label, String Function(double value) format) =>
      _Figures(
        label: label,
        yours: format(phase.yours),
        reference: format(phase.reference),
        referenceName: referenceName,
      );
}

class _Sentence extends StatelessWidget {
  const _Sentence(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.typography.bodyLarge?.copyWith(
      color: context.palette.inkMuted,
    ),
  );
}

class _Figures extends StatelessWidget {
  const _Figures({
    required this.label,
    required this.yours,
    required this.reference,
    required this.referenceName,
  });

  final String label;
  final String yours;
  final String reference;
  final String referenceName;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Expanded(
        child: _Figure(value: yours, label: label),
      ),
      const SizedBox(width: AppSpacing.lg),
      Expanded(
        child: _Figure(
          value: reference,
          label: context.strings.analysisOnLap(referenceName),
        ),
      ),
    ],
  );
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: AppTypography.numeric(
              size: 24,
              color: palette.ink,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// The chart and the split by phase, closed until asked for.
class _SpeedData extends StatefulWidget {
  const _SpeedData({
    required this.sector,
    required this.focus,
    required this.lapNumber,
    required this.referenceName,
  });

  final SectorVerdict sector;
  final PhaseVerdict focus;
  final int lapNumber;
  final String referenceName;

  @override
  State<_SpeedData> createState() => _SpeedDataState();
}

class _SpeedDataState extends State<_SpeedData> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TextStyle? note = context.typography.bodyMedium?.copyWith(
      color: palette.inkMuted,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          expanded: _isOpen,
          child: RlPressable(
            onPressed: () => setState(() => _isOpen = !_isOpen),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _isOpen
                          ? strings.analysisHideData
                          : strings.analysisShowData,
                      style: context.typography.labelLarge?.copyWith(
                        color: palette.accent,
                      ),
                    ),
                  ),
                  RotatedBox(
                    quarterTurns: _isOpen ? 3 : 1,
                    child: RlGlyph(
                      RlGlyphs.chevronRight,
                      size: 18,
                      color: palette.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : AppDurations.quick,
          curve: AppCurves.standard,
          alignment: Alignment.topCenter,
          child: !_isOpen
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SectorSpeedChart(
                      sector: widget.sector,
                      lapNumber: widget.lapNumber,
                      referenceName: widget.referenceName,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      strings.analysisTimeByPhase(widget.referenceName),
                      style: note,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    // One third each, under the third of the chart it measures.
                    Row(
                      children: <Widget>[
                        for (final PhaseVerdict phase in widget.sector.phases)
                          Expanded(
                            child: _Phase(
                              phase: phase,
                              isFocus: phase == widget.focus,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

String _seconds(AppStrings strings, int milliseconds) =>
    strings.scoreSignedSeconds(
      // Shown to a hundredth, so anything smaller would print as "−0.00".
      ScoreNotes.signedSeconds(milliseconds.abs() < 5 ? 0 : milliseconds),
    );

/// One phase's share of the sector's time. The three add up to the sector.
class _Phase extends StatelessWidget {
  const _Phase({required this.phase, required this.isFocus});

  final PhaseVerdict phase;
  final bool isFocus;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return MergeSemantics(
      child: Column(
        children: <Widget>[
          Text(
            switch (phase.phase) {
              SectorPhase.entry => strings.analysisPhaseEntry,
              SectorPhase.middle => strings.analysisPhaseMiddle,
              SectorPhase.exit => strings.analysisPhaseExit,
            },
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            _seconds(strings, phase.deltaMs),
            style: AppTypography.numeric(
              size: 17,
              color: isFocus ? palette.danger : palette.inkMuted,
              weight: isFocus ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
