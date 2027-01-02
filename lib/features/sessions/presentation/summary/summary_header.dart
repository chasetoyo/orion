import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../widgets/session_title.dart';

/// The summary's fixed top row: back, which session this is, and the menu.
class SummaryHeader extends StatelessWidget {
  const SummaryHeader({
    required this.session,
    required this.onMenu,
    this.byline,
    super.key,
  });

  final StoredSession session;

  /// Null on a session with nothing to do to it.
  final VoidCallback? onMenu;

  /// Whose session it is, when it isn't this driver's.
  final Widget? byline;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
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
                  if (when.isNotEmpty)
                    Text(
                      when,
                      style: context.typography.bodySmall?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                  ?byline,
                ],
              ),
            ),
          ),
          if (onMenu != null) ...<Widget>[
            const SizedBox(width: AppSpacing.md),
            RlIconButton(
              icon: const RlGlyph(RlGlyphs.more),
              semanticLabel: strings.summaryMoreOptions,
              onPressed: onMenu,
            ),
          ],
        ],
      ),
    );
  }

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
