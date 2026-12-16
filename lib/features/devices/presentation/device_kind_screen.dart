import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import 'pairing_screen.dart';
import 'widgets/device_card.dart';
import 'widgets/device_icon_placeholder.dart';

/// Device families the app can pair, in the order the screen offers them.
const List<ApiDeviceType> pairableDeviceTypes = <ApiDeviceType>[
  ApiDeviceType.veepeak,
  ApiDeviceType.raceBoxMini,
];

/// Asks which kind of device is being paired, then carries the driver through
/// pairing it and hands the finished [ApiDevice] back.
///
/// A pushed screen rather than the sheet this used to be. The rows carry the
/// same artwork and the same two lines as the cards on the list behind them, so
/// picking hardware to add looks like the thing being added — which a sheet's
/// cramped rows could not do.
///
/// [PairingScreen] is pushed from here rather than by the caller, so it stays
/// on the stack under it: a back gesture on the pairing screen lands on the
/// type picker, not on the list two screens back. A successful pair instead
/// pops this screen too, with the finished device, so the caller lands
/// directly on the list rather than passing back through the picker.
///
/// [paired] is the set of types the account already holds. Perseus allows one
/// device of each type, so those cards are shown disabled rather than removed:
/// a driver who cannot find RaceBox in the list is worse off than one who can
/// see it greyed out and read why.
class DeviceKindScreen extends StatelessWidget {
  const DeviceKindScreen({this.paired = const <ApiDeviceType>{}, super.key});

  static Route<ApiDevice> route({
    Set<ApiDeviceType> paired = const <ApiDeviceType>{},
  }) => MaterialPageRoute<ApiDevice>(
    builder: (_) => DeviceKindScreen(paired: paired),
  );

  final Set<ApiDeviceType> paired;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlScaffold(
      appBar: RlAppBar(title: strings.pairingTitle, showBackButton: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, AppSpacing.lg, 0, AppSpacing.xxl),
        children: <Widget>[
          RlPageWidth(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    child: Text(
                      strings.pairingPickTypeTitle,
                      style: context.typography.bodyLarge?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  for (
                    int i = 0;
                    i < pairableDeviceTypes.length;
                    i++
                  ) ...<Widget>[
                    if (i > 0) const SizedBox(height: AppSpacing.md),
                    RlEntrance(
                      index: i,
                      child: _KindCard(
                        type: pairableDeviceTypes[i],
                        isPaired: paired.contains(pairableDeviceTypes[i]),
                        onTap: () => _pair(context, pairableDeviceTypes[i]),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  RlEntrance(
                    index: pairableDeviceTypes.length,
                    child: _KindCard.comingSoon(
                      name: strings.devicesTypeRaceBoxMicro,
                      note: strings.pairingComingSoon,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pushes the scan/pairing flow for [type] and, on success, pops this screen
/// too — chained straight after the pairing screen's own pop, with no `await`
/// gap between them, so both leave in the same frame and the driver sees one
/// motion back to the device list rather than a stop on the picker in between.
Future<void> _pair(BuildContext context, ApiDeviceType type) async {
  final NavigatorState navigator = Navigator.of(context);
  final ApiDevice? paired = await navigator.push(PairingScreen.route(type));
  if (paired != null && context.mounted) navigator.pop(paired);
}

/// One pairable family: its mark, what it is called, and what it does.
///
/// The trailing mark is an affordance, not a second button — the whole card
/// takes the tap. It keeps its 32pt box whether or not the type is available,
/// because a status *word* there is as wide as its translation and pushed the
/// row past the edge of a narrow phone; the reason the card is inert belongs on
/// the line that already carries prose.
class _KindCard extends StatelessWidget {
  const _KindCard({
    required ApiDeviceType this.type,
    required this.isPaired,
    required VoidCallback this.onTap,
  }) : comingSoonName = null,
       comingSoonNote = null;

  /// Hardware that is on the way: shown so a driver who owns it knows to wait,
  /// and inert because there is nothing to pair yet.
  const _KindCard.comingSoon({required String name, required String note})
    : type = null,
      isPaired = false,
      onTap = null,
      comingSoonName = name,
      comingSoonNote = note;

  final ApiDeviceType? type;
  final bool isPaired;
  final VoidCallback? onTap;
  final String? comingSoonName;
  final String? comingSoonNote;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ApiDeviceType? kind = type;
    final String? role = kind == null
        ? comingSoonNote
        : DeviceCard.roleLabel(strings, kind);
    final bool inert = isPaired || kind == null;

    return RlPressable(
      onPressed: inert ? null : onTap,
      scale: 0.995,
      highlight: inert ? null : palette.ink.withValues(alpha: 0.04),
      child: Opacity(
        // The card is greyed as a whole rather than tone by tone: the artwork
        // is painted, not text, and a mark left at full strength above a faded
        // label reads as a rendering fault.
        opacity: inert ? 0.5 : 1,
        child: RlCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: <Widget>[
              const DeviceIconPlaceholder(size: 44),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      comingSoonName ?? DeviceCard.typeLabel(strings, kind!),
                      style: context.typography.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (isPaired || role != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        isPaired ? strings.devicesAlreadyPaired : role!,
                        style: context.typography.bodySmall?.copyWith(
                          color: palette.inkFaint,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (!inert) ...<Widget>[
                const SizedBox(width: AppSpacing.md),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: palette.inkFaint,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
