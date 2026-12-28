import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/sessions_providers.dart';

/// What a compared lap is called: "Lap 4", with its day when another session
/// drove it.
typedef ComparedLap = ({String lap, String? date});

/// Names [other] as seen from the session [here].
ComparedLap watchComparedLap(
  WidgetRef ref,
  AppStrings strings, {
  required String here,
  required LapKey other,
}) {
  final DateTime? at = other.sessionId == here
      ? null
      : ref.watch(sessionByIdProvider(other.sessionId)).valueOrNull?.startedAt;
  return (
    lap: strings.sessionSummaryLapNumber(other.lapNumber),
    date: at == null
        ? null
        : DateFormatting.dayMonth(at.toLocal(), strings.localeName),
  );
}

/// Opens the lap picker, and says what is being compared with. The date gets a
/// line of its own, so a lap from another day is as readable as one from today.
class ComparePill extends StatelessWidget {
  const ComparePill({
    required this.against,
    required this.onTap,
    this.date,
    super.key,
  }) : _inHeader = false;

  /// As tall as the round buttons it shares an app bar with, and never so wide
  /// that it squeezes out what is centred there.
  const ComparePill.header({
    required this.against,
    required this.onTap,
    this.date,
    super.key,
  }) : _inHeader = true;

  final bool _inHeader;

  /// Null while nothing is compared.
  final String? against;
  final String? date;

  /// Null while there is nothing to compare yet.
  final VoidCallback? onTap;

  static const double _height = 48;
  static const double _headerMaxWidth = 116;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String? against = this.against;
    final Color ink = against == null ? palette.ink : palette.accent;
    final String title = against == null
        ? strings.compareAction
        : strings.compareVs(against);
    final Widget label = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.compare_arrows_rounded,
          size: _inHeader ? 16 : 18,
          color: ink,
        ),
        SizedBox(width: _inHeader ? AppSpacing.xs : AppSpacing.sm),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: context.typography.labelLarge?.copyWith(color: ink),
            ),
            if (date case final String date)
              Text(
                date,
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
          ],
        ),
      ],
    );
    return RlPressable(
      onPressed: onTap,
      scale: 0.96,
      semanticLabel: <String>[title, ?date].join(', '),
      child: Container(
        height: _inHeader ? RlIconButton.extent : null,
        constraints: _inHeader
            ? const BoxConstraints(maxWidth: _headerMaxWidth)
            : const BoxConstraints(minHeight: _height),
        padding: EdgeInsets.symmetric(
          horizontal: _inHeader ? AppSpacing.sm : AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: against == null
              ? palette.surfaceRaised
              : palette.accent.withValues(alpha: 0.10),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
        ),
        child: _inHeader
            ? FittedBox(fit: BoxFit.scaleDown, child: label)
            : label,
      ),
    );
  }
}
