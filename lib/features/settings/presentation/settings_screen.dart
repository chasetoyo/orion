import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../application/units_controller.dart';

/// Settings.
///
/// Every choice here opens a bottom sheet — the app has no dialogs.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen());

  Future<void> _pickThemeMode(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final ThemeMode current = ref.read(themeModeProvider);

    final ThemeMode? picked = await showRlSheet<ThemeMode>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: strings.settingsAppearance,
        children: <Widget>[
          for (final ThemeMode mode in ThemeMode.values)
            _ChoiceRow(
              label: _themeModeLabel(mode, strings),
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
            _ChoiceRow(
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

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.authSignOutSheetTitle,
      message: strings.authSignOutSheetBody,
      confirmLabel: strings.authSignOutAction,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;
    await ref.read(authServiceProvider).signOut();
  }

  static String _themeModeLabel(ThemeMode mode, AppStrings strings) {
    return switch (mode) {
      ThemeMode.system => strings.settingsThemeSystem,
      ThemeMode.light => strings.settingsThemeLight,
      ThemeMode.dark => strings.settingsThemeDark,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final UnitSystem units = ref.watch(unitsProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsTitle, showBackButton: true),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.sm,
        ),
        children: <Widget>[
          RlSectionHeader(label: strings.settingsAppearance),
          RlListRow(
            label: strings.settingsAppearance,
            icon: Icons.contrast_rounded,
            value: _themeModeLabel(themeMode, strings),
            onTap: () => _pickThemeMode(context, ref),
          ),
          Divider(color: palette.hairline),
          RlListRow(
            label: strings.settingsUnits,
            icon: Icons.speed_rounded,
            value: units.label(strings),
            onTap: () => _pickUnits(context, ref),
          ),
          RlSectionHeader(label: strings.settingsAccount),
          RlListRow(
            label: strings.authSignOutAction,
            icon: Icons.logout_rounded,
            tone: palette.danger,
            onTap: () => _confirmSignOut(context, ref),
          ),
        ],
      ),
    );
  }
}

/// A selectable row inside a picker sheet.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlListRow(
      label: label,
      onTap: onTap,
      tone: selected ? palette.accent : null,
      trailing: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        size: 20,
        color: selected ? palette.accent : palette.inkFaint,
      ),
    );
  }
}
