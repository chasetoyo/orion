import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../widgets/session_title.dart';

/// The summary's fixed top row: back, which session this is, and the menu.
///
/// Its second line is the date until [showBestLap], when the page's own best
/// lap has scrolled away and the header keeps it in view instead.
class SummaryHeader extends StatelessWidget {
  const SummaryHeader({
    required this.session,
    required this.showBestLap,
    required this.onMenu,
    super.key,
  });

  final StoredSession session;
  final bool showBestLap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final LapTime? best = session.isFreeDrive ? null : session.summary?.bestLap;
    final String when = _when(context, strings);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          RlIconButton(
            icon: const RlGlyph(RlGlyphs.chevronLeft),
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: RlIconButton.extent),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    header: true,
                    // Wraps rather than shrinking: the track name is what the
                    // page is about.
                    child: Text(
                      sessionTitle(session, strings),
                      style: context.typography.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        height: 1.25,
                      ),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: AppDurations.quick,
                    switchInCurve: AppCurves.standard,
                    layoutBuilder: (Widget? current, List<Widget> previous) =>
                        Stack(
                          alignment: AlignmentDirectional.centerStart,
                          children: <Widget>[...previous, ?current],
                        ),
                    child: best != null && showBestLap
                        ? _BestLap(best: best)
                        : when.isEmpty
                        ? const SizedBox.shrink()
                        : Text(when, style: _quiet(context)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          RlIconButton(
            icon: const RlGlyph(RlGlyphs.more),
            semanticLabel: strings.summaryMoreOptions,
            onPressed: onMenu,
          ),
        ],
      ),
    );
  }

  static TextStyle? _quiet(BuildContext context) => context.typography.bodySmall
      ?.copyWith(fontSize: 13, color: context.palette.inkMuted);

  /// "28 Dec 2026 · Full", or for a free drive, which has no layout, when it
  /// ran.
  String _when(BuildContext context, AppStrings strings) {
    final DateTime? started = session.startedAt?.toLocal();
    final DateTime? ended = session.endedAt?.toLocal();
    final bool use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    String clock(DateTime time) => DateFormatting.clockTime(
      time,
      strings.localeName,
      use24Hour: use24Hour,
    );
    return <String>[
      if (started != null)
        DateFormatting.sessionDate(started, strings.localeName),
      if (!session.isFreeDrive)
        ?session.configName
      else if (started != null && ended != null)
        strings.freeDriveTimeRange(clock(started), clock(ended)),
    ].join(' · ');
  }
}

class _BestLap extends StatelessWidget {
  const _BestLap({required this.best});

  final LapTime best;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: best.shortLabel,
            style: AppTypography.numericIn(
              context,
              size: 13,
              color: context.palette.success,
            ).copyWith(letterSpacing: -0.3),
          ),
          TextSpan(text: '  ${context.strings.summaryBestLapTitle}'),
        ],
      ),
      style: SummaryHeader._quiet(context),
    );
  }
}
