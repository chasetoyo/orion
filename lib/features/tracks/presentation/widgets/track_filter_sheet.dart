import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_track.dart';
import '../../../../services/location/location_providers.dart';
import '../../../../services/location/location_service.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/location_access_controller.dart';
import '../../application/track_filters.dart';
import '../../application/tracks_providers.dart';

/// Sort and filter, in a sheet — the app has no dialogs.
///
/// Changes apply live to the list behind the sheet rather than on dismissal,
/// so the effect of a choice is visible while still deciding.
Future<void> showTrackFilterSheet(BuildContext context) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) => const _TrackFilterSheet(),
  );
}

/// One ordering, showing whichever of its directions is currently in force —
/// so the row a second tap flips reads back what that tap did.
class _SortRow extends ConsumerWidget {
  const _SortRow({required this.option, required this.current});

  /// The ordering this row stands for, in its forward direction.
  final TrackSort option;

  /// The whole filter's sort, which may be this row's reverse or another row's
  /// ordering entirely.
  final TrackSort current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool selected = current.option == option;
    final TrackSort shown = selected ? current : option;

    return RlSortRow(
      label: shown.label(context.strings),
      icon: shown.icon,
      selected: selected,
      reversible: shown.isReversible,
      onTap: () => ref
          .read(trackFiltersProvider.notifier)
          .setSort(selected ? shown.flipped : option),
    );
  }
}

class _TrackFilterSheet extends ConsumerWidget {
  const _TrackFilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final TrackFilters filters = ref.watch(trackFiltersProvider);
    final TrackFiltersController controller = ref.read(
      trackFiltersProvider.notifier,
    );
    final bool distanceUnavailable = ref.watch(distanceSortUnavailableProvider);
    final LocationAvailability availability =
        ref.watch(locationAvailabilityProvider).valueOrNull ??
        LocationAvailability.denied;
    final bool requesting = ref.watch(locationAccessControllerProvider);

    return RlSheet(
      title: strings.tracksSortFilterTitle,
      actions: <Widget>[
        RlButton(
          label: strings.tracksFilterApply,
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          label: strings.tracksFilterClear,
          variant: RlButtonVariant.ghost,
          // Nothing to clear is a disabled button, not a no-op tap.
          onPressed: filters.isDefault ? null : controller.clear,
        ),
      ],
      children: <Widget>[
        RlSheetSection(
          label: strings.tracksSortSection,
          children: <Widget>[
            for (final TrackSort option in TrackSort.options)
              _SortRow(option: option, current: filters.sort),
            if (distanceUnavailable) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              RlNotice(
                message: availability == LocationAvailability.deniedForever
                    ? strings.tracksLocationDeniedForever
                    : strings.tracksLocationUnavailable,
                tone: RlNoticeTone.info,
                // The notice used to be a dead end: it named the problem and
                // offered nothing, so a driver read "no location" and had
                // nowhere to go. The controller decides between a prompt and a
                // trip to settings, since only it knows which the OS will still
                // honour.
                actionLabel: availability.isRequestable
                    ? strings.tracksLocationAllow
                    : strings.tracksLocationSettings,
                isBusy: requesting,
                onAction: ref
                    .read(locationAccessControllerProvider.notifier)
                    .request,
              ),
            ],
          ],
        ),
        RlSheetSection(
          label: strings.tracksFilterCreatorSection,
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                for (final TrackCreator creator in TrackCreator.values)
                  RlChip(
                    label: creator.label(strings),
                    icon: creator.icon,
                    selected: filters.creator == creator,
                    // Two mutually exclusive answers, so tapping the selected
                    // one is a no-op rather than a way to select neither.
                    onTap: () => controller.setCreator(creator),
                  ),
              ],
            ),
          ],
        ),
        RlSheetSection(
          label: strings.tracksFilterTypeSection,
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                for (final TrackType type in <TrackType>[
                  TrackType.car,
                  TrackType.kart,
                ])
                  RlChip(
                    label: type.label(strings),
                    icon: type.icon,
                    selected: filters.types.contains(type),
                    onTap: () => controller.toggleType(type),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
