import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../application/units_controller.dart';
import 'widgets/settings_choice_row.dart';

/// How the app looks and what it measures in.
///
/// Every choice here opens a bottom sheet — the app has no dialogs.
class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const AppearanceSettingsScreen());

  static String themeModeLabel(ThemeMode mode, AppStrings strings) {
    return switch (mode) {
      ThemeMode.system => strings.settingsThemeSystem,
      ThemeMode.light => strings.settingsThemeLight,
      ThemeMode.dark => strings.settingsThemeDark,
    };
  }

  Future<void> _pickThemeMode(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final ThemeMode current = ref.read(themeModeProvider);

    final ThemeMode? picked = await showRlSheet<ThemeMode>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: strings.settingsTheme,
        children: <Widget>[
          for (final ThemeMode mode in ThemeMode.values)
            SettingsChoiceRow(
              label: themeModeLabel(mode, strings),
              selected: mode == current,
              onTap: () => Navigator.of(sheetContext).pop(mode),
            ),
        ],
      ),
    );
    if (picked != null) {
      await ref.read(themeModeProvider.notifier).set(picked);
    }
  }

  Future<void> _pickUnits(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final UnitSystem current = ref.read(unitsProvider);

    final UnitSystem? picked = await showRlSheet<UnitSystem>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: strings.settingsUnits,
        children: <Widget>[
          for (final UnitSystem units in UnitSystem.values)
            SettingsChoiceRow(
              label: units.label(strings),
              selected: units == current,
              onTap: () => Navigator.of(sheetContext).pop(units),
            ),
        ],
      ),
    );
    if (picked != null) {
      await ref.read(unitsProvider.notifier).set(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final UnitSystem units = ref.watch(unitsProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsAppearance, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.sm,
          ),
          children: <Widget>[
            RlListRow(
              label: strings.settingsTheme,
              icon: Icons.contrast_rounded,
              value: themeModeLabel(themeMode, strings),
              onTap: () => _pickThemeMode(context, ref),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.settingsUnits,
              icon: Icons.speed_rounded,
              value: units.label(strings),
              onTap: () => _pickUnits(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}
