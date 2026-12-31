import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/color_safe_controller.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_switch_row.dart';
import '../application/units_controller.dart';
import 'widgets/settings_choice_row.dart';

/// How the app looks and what it measures in.
///
/// Every choice here opens a bottom sheet — the app has no dialogs.
class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'appearance_settings'),
    builder: (_) => const AppearanceSettingsScreen(),
  );

  static String themeModeLabel(ThemeMode mode, AppStrings strings) {
    return switch (mode) {
      ThemeMode.system => strings.settingsThemeSystem,
      ThemeMode.light => strings.settingsThemeLight,
      ThemeMode.dark => strings.settingsThemeDark,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final UnitSystem units = ref.watch(unitsProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsAppearance, showBackButton: true),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        children: <Widget>[
          RlSectionHeader(label: strings.settingsTheme),
          RlGroup(
            children: <Widget>[
              for (final ThemeMode mode in ThemeMode.values)
                SettingsChoiceRow(
                  label: themeModeLabel(mode, strings),
                  selected: mode == themeMode,
                  onTap: () => ref.read(themeModeProvider.notifier).set(mode),
                ),
            ],
          ),
          RlSectionHeader(label: strings.settingsColors),
          RlGroup(
            children: <Widget>[
              RlSwitchRow(
                label: strings.settingsColorSafe,
                subtitle: strings.settingsColorSafeDetail,
                value: ref.watch(colorSafeProvider),
                onChanged: (bool enabled) =>
                    ref.read(colorSafeProvider.notifier).set(enabled: enabled),
              ),
            ],
          ),
          RlSectionHeader(label: strings.settingsUnits),
          RlGroup(
            children: <Widget>[
              for (final UnitSystem system in UnitSystem.values)
                SettingsChoiceRow(
                  label: system.title(strings),
                  subtitle: system.detail(strings),
                  selected: system == units,
                  onTap: () => ref.read(unitsProvider.notifier).set(system),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
