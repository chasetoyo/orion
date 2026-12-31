import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_nav_card.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import 'pairing_screen.dart';

/// Asks whose GPS device is being paired, because each make is scanned for by
/// its own name and spoken to in its own way.
///
/// [PairingScreen] is pushed from here rather than by the caller, so a back
/// gesture on it lands on this question. A successful pair pops this screen
/// too, and the driver sees one motion back to where they started.
class AddGpsDeviceScreen extends StatelessWidget {
  const AddGpsDeviceScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'add_gps_device'),
    builder: (_) => const AddGpsDeviceScreen(),
  );

  Future<void> _pair(BuildContext context, ApiDeviceType type) async {
    final NavigatorState navigator = Navigator.of(context);
    final ApiDevice? paired = await navigator.push(PairingScreen.route(type));
    if (paired != null && context.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlScaffold(
      appBar: RlAppBar(title: strings.pairingGpsTitle, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.section,
            AppSpacing.gutter,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            RlNavCard(
              title: strings.devicesBrandRaceBox,
              subtitle: strings.devicesBrandRaceBoxModels,
              icon: Icons.satellite_alt_rounded,
              onTap: () => _pair(context, ApiDeviceType.raceBoxMini),
            ),
            const SizedBox(height: AppSpacing.md),
            RlNavCard(
              title: strings.devicesBrandDragy,
              subtitle: strings.devicesBrandDragyModels,
              icon: Icons.satellite_alt_rounded,
              onTap: () => _pair(context, ApiDeviceType.dragy),
            ),
          ],
        ),
      ),
    );
  }
}
