import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_session.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_page_width.dart';
import '../../application/session_type_controller.dart';

/// How a discipline is named and drawn, everywhere it is shown.
///
/// An extension rather than fields on [SessionType] itself: the enum lives in
/// the API layer, which knows nothing of `AppStrings` or Material icons and
/// must go on knowing nothing of them.
extension SessionTypeDisplay on SessionType {
  String label(AppStrings strings) => switch (this) {
    SessionType.circuit => strings.sessionTypeCircuit,
    SessionType.hillClimb => strings.sessionTypeHillClimb,
    SessionType.freeDrive => strings.sessionTypeFreeDrive,
    SessionType.drag => strings.sessionTypeDrag,
  };

  /// The name as it reads mid-sentence — "a free drive isn't timed…" — which
  /// is a different string, not a `toLowerCase()` of the first: several of
  /// these gain a noun there that the chip has no room for.
  String phrase(AppStrings strings) => switch (this) {
    SessionType.circuit => strings.sessionTypeLowerCircuit,
    SessionType.hillClimb => strings.sessionTypeLowerHillClimb,
    SessionType.freeDrive => strings.sessionTypeLowerFreeDrive,
    SessionType.drag => strings.sessionTypeLowerDrag,
  };

  IconData get icon => switch (this) {
    // A closed loop, a gradient, an open road and a light tree — each one the
    // shape of the discipline rather than a badge that has to be learned.
    SessionType.circuit => Icons.flag_outlined,
    SessionType.hillClimb => Icons.terrain_outlined,
    SessionType.freeDrive => Icons.explore_outlined,
    SessionType.drag => Icons.bolt_outlined,
  };
}

/// The discipline chooser, at the head of the lap timer.
///
/// **Above the branch, not inside it.** What the driver is about to do decides
/// which timer they get — a circuit session needs a track and a start line, the
/// other three need neither — so the choice cannot live in a screen that has
/// already assumed one. It is a row of chips rather than a sheet because it is
/// the first thing read on the page and its answer is nearly always already
/// right: a driver at a track day never opens it, and one about to go for a
/// drive changes it in a single tap.
class SessionTypeBar extends ConsumerWidget {
  const SessionTypeBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SessionType selected = ref.watch(sessionTypeProvider);

    return RlPageWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.gutter,
              AppSpacing.gutter,
              AppSpacing.sm,
            ),
            child: RlSectionHeader(label: strings.sessionTypeSection),
          ),
          // Scrolls rather than wraps: four chips fit a phone, and a locale
          // whose names are longer should push the last one off the edge to be
          // reached, not fold the row onto a second line and move everything
          // below it down.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: Row(
              children: <Widget>[
                // `selectable`, not `values`: the app reads four disciplines
                // off the wire and offers the two it can honestly run.
                for (final SessionType type in SessionType.selectable)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: RlChip(
                      label: type.label(strings),
                      icon: type.icon,
                      selected: type == selected,
                      onTap: () =>
                          ref.read(sessionTypeProvider.notifier).select(type),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
