import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_motion.dart';
import '../../../sessions/application/session_listing.dart';
import '../../../sessions/presentation/session_summary_screen.dart';
import '../../../sessions/presentation/widgets/session_row.dart';
import '../../application/track_sessions.dart';

/// What the driver has done on this circuit, at the foot of the track page.
///
/// Collapsed to the latest session by default. Somebody opening a track is
/// usually about to drive it and wants one number — what they did here last
/// time — not a history; and on a well-used circuit the full list would be
/// longer than everything above it put together.
///
/// No sorting and no filtering on purpose. Those live on the Sessions tab,
/// where the list is the point; here it is context, and a second set of
/// controls would compete with the layouts this screen exists to show.
class TrackSessionsSection extends ConsumerStatefulWidget {
  const TrackSessionsSection({required this.trackId, super.key});

  final String trackId;

  @override
  ConsumerState<TrackSessionsSection> createState() =>
      _TrackSessionsSectionState();
}

class _TrackSessionsSectionState extends ConsumerState<TrackSessionsSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<StoredSession> sessions = ref.watch(
      sessionsForTrackProvider(widget.trackId),
    );

    final List<StoredSession> shown = _expanded
        ? sessions
        : sessions.take(1).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.xl,
            AppSpacing.page,
            AppSpacing.sm,
          ),
          child: RlSectionHeader(label: strings.trackSessionsSection),
        ),

        if (sessions.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              0,
              AppSpacing.page,
              AppSpacing.xl,
            ),
            child: Text(
              strings.trackSessionsEmpty,
              style: context.typography.bodyMedium?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          )
        else ...<Widget>[
          for (int i = 0; i < shown.length; i++)
            RlEntrance(
              key: ValueKey<String>(shown[i].id),
              index: i,
              child: SessionRow(
                listing: SyncedSessionListing(session: shown[i]),
                // Flat rows: the list sits on the page, not in cards.
                filled: false,
                // The circuit is drawn full-width at the top of this very
                // screen; repeating it once per row would be the same shape
                // three times over.
                showLayout: false,
                onTap: () => Navigator.of(
                  context,
                ).push(SessionSummaryScreen.route(shown[i].id)),
              ),
            ),

          // Only offered when there is something behind the fold. One session
          // on a track is the common case, and a "Show all 1" would be a
          // control that does nothing.
          if (sessions.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                AppSpacing.xl,
              ),
              child: RlButton(
                label: _expanded
                    ? strings.trackSessionsShowLatest
                    : strings.trackSessionsShowAll(sessions.length),
                variant: RlButtonVariant.ghost,
                onPressed: () => setState(() => _expanded = !_expanded),
              ),
            )
          else
            const SizedBox(height: AppSpacing.xl),
        ],
      ],
    );
  }
}
