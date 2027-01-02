import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../share_session_sheet.dart';
import '../widgets/session_title.dart';

enum SessionMenuChoice { access, share, export, delete }

/// The summary's overflow menu, headed by the session it acts on. Null when
/// it is dismissed.
Future<SessionMenuChoice?> showSessionMenu({
  required BuildContext context,
  required StoredSession session,
  required StoredTrackConfig? config,
}) => showRlSheet<SessionMenuChoice>(
  context: context,
  builder: (BuildContext sheetContext) {
    final AppStrings strings = sheetContext.strings;
    return RlSheet.headed(
      header: _SessionHeader(session: session, config: config),
      children: <Widget>[
        if (ShareSessionSheet.canShare(session))
          RlListRow(
            label: strings.summaryShare,
            glyph: RlGlyphs.share,
            showChevron: false,
            onTap: () =>
                Navigator.of(sheetContext).pop(SessionMenuChoice.share),
          ),
        RlListRow(
          label: strings.accessTitle,
          glyph: RlGlyphs.person,
          showChevron: false,
          onTap: () => Navigator.of(sheetContext).pop(SessionMenuChoice.access),
        ),
        RlListRow(
          label: strings.summaryExport,
          glyph: RlGlyphs.fileDown,
          showChevron: false,
          onTap: () => Navigator.of(sheetContext).pop(SessionMenuChoice.export),
        ),
        RlListRow(
          label: strings.summaryDelete,
          glyph: RlGlyphs.trash,
          tone: sheetContext.palette.destructive,
          showChevron: false,
          onTap: () => Navigator.of(sheetContext).pop(SessionMenuChoice.delete),
        ),
      ],
    );
  },
);

class _SessionHeader extends StatelessWidget {
  const _SessionHeader({required this.session, required this.config});

  static const double _markSize = 56;

  final StoredSession session;
  final StoredTrackConfig? config;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final DateTime? started = session.startedAt;
    final String detail = <String>[
      ?session.summary?.bestLap?.shortLabel,
      if (started != null)
        DateFormatting.dayMonth(started.toLocal(), strings.localeName),
    ].join(' · ');

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Row(
          children: <Widget>[
            // A drive has no layout, and the undriven ring would read as one
            // that is missing.
            if (!session.isFreeDrive) ...<Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.canvas,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.lg),
                  ),
                ),
                child: TrackLayoutMark(
                  config: config,
                  size: _markSize,
                  color: palette.accent,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      sessionTitle(session, strings),
                      style: context.typography.titleMedium,
                    ),
                  ),
                  if (detail.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      detail,
                      style: context.typography.bodyMedium?.copyWith(
                        color: palette.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
