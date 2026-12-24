import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/session_filters.dart';
import '../../application/sessions_providers.dart';
import 'session_date_sheets.dart';

/// Sort and filter, in a sheet — the app has no dialogs.
///
/// Changes apply live to the list behind the sheet rather than on dismissal,
/// same as the tracks equivalent, so the effect of a choice — including a
/// custom date range as it's built up — is visible while still deciding.
Future<void> showSessionFilterSheet(BuildContext context) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) => const _SessionFilterSheet(),
  );
}

/// One ordering, showing whichever of its directions is currently in force —
/// so the row a second tap flips reads back what that tap did.
class _SortRow extends ConsumerWidget {
  const _SortRow({required this.option, required this.current});

  /// The ordering this row stands for, in its forward direction.
  final SessionSort option;

  /// The whole filter's sort, which may be this row's reverse or another row's
  /// ordering entirely.
  final SessionSort current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool selected = current.option == option;
    final SessionSort shown = selected ? current : option;

    return RlSortRow(
      label: shown.label(context.strings),
      icon: shown.icon,
      selected: selected,
      reversible: shown.isReversible,
      onTap: () => ref
          .read(sessionFiltersProvider.notifier)
          .setSort(selected ? shown.flipped : option),
    );
  }
}

class _SessionFilterSheet extends ConsumerWidget {
  const _SessionFilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SessionFilters filters = ref.watch(sessionFiltersProvider);
    final SessionFiltersController controller = ref.read(
      sessionFiltersProvider.notifier,
    );

    return RlSheet(
      title: strings.sessionsSortFilterTitle,
      actions: <Widget>[
        RlButton(
          label: strings.sessionsFilterApply,
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          label: strings.sessionsFilterClear,
          variant: RlButtonVariant.ghost,
          // Nothing to clear is a disabled button, not a no-op tap.
          onPressed: filters.isDefault ? null : controller.clear,
        ),
      ],
      children: <Widget>[
        RlSheetSection(
          label: strings.sessionsSortSection,
          children: <Widget>[
            for (final SessionSort option in SessionSort.options)
              _SortRow(option: option, current: filters.sort),
          ],
        ),
        RlSheetSection(
          label: strings.sessionsShowSection,
          children: <Widget>[
            RlChip(
              label: strings.sessionsPersonalBestsOnly,
              icon: Icons.emoji_events_outlined,
              selected: filters.personalBestsOnly,
              onTap: controller.togglePersonalBestsOnly,
            ),
          ],
        ),
        RlSheetSection(
          label: strings.sessionsDateRangeSection,
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                for (final SessionDateRange range in SessionDateRange.values)
                  RlChip(
                    label: range.label(strings),
                    icon: range.icon,
                    selected: filters.range == range,
                    onTap: () =>
                        _selectRange(context, controller, filters, range),
                  ),
              ],
            ),
            if (filters.range == SessionDateRange.custom &&
                filters.from != null &&
                filters.to != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                '${DateFormatting.mediumDate(filters.from!, strings.localeName)}'
                ' – '
                '${DateFormatting.mediumDate(filters.to!, strings.localeName)}',
                style: context.typography.bodySmall,
              ),
            ],
          ],
        ),
        // Room between the last section and the buttons, which sit right under
        // the content otherwise.
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  /// A preset applies immediately. Custom opens two sequential date pickers
  /// — the second bounded by whatever the first returned, so an end date
  /// before the start is never offerable.
  Future<void> _selectRange(
    BuildContext context,
    SessionFiltersController controller,
    SessionFilters filters,
    SessionDateRange range,
  ) async {
    if (range != SessionDateRange.custom) {
      controller.setDateRange(range);
      return;
    }

    final AppStrings strings = context.strings;
    final DateTime? from = await SessionDateSheets.pick(
      context: context,
      title: strings.sessionsDateRangeFromSheetTitle,
      current: filters.from,
    );
    if (from == null || !context.mounted) return;

    final DateTime? to = await SessionDateSheets.pick(
      context: context,
      title: strings.sessionsDateRangeToSheetTitle,
      current: filters.to,
      earliest: from,
    );
    if (to == null || !context.mounted) return;

    controller.setCustomRange(from, to);
  }
}
