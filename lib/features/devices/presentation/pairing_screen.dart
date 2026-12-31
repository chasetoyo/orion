import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/discovered_device.dart';
import '../../../widgets/rl_activity_dots.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_signal_strength.dart';
import '../application/pairing_controller.dart';
import 'device_label.dart';
import 'widgets/bluetooth_gate.dart';

/// Scans for one kind of device and pairs the one the driver taps.
///
/// Pops with the created [ApiDevice] so the list can show the new card without
/// a round trip.
class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({required this.type, super.key});

  static Route<ApiDevice> route(ApiDeviceType type) =>
      MaterialPageRoute<ApiDevice>(
        settings: const RouteSettings(name: 'pairing'),
        builder: (_) => PairingScreen(type: type),
      );

  final ApiDeviceType type;

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  /// Whether the radio has been asked about yet. The body is held back until
  /// it has: the scan state starts out as "Scanning…", and showing that behind
  /// the sheet would have the screen claiming to do the one thing the sheet is
  /// explaining it cannot.
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_scan());
    });
  }

  /// Nothing on this screen means anything without the radio, so a refusal
  /// leaves rather than parking on a screen that can only apologise. The
  /// driver is returned to the list they pressed Add from, having read why in
  /// the sheet.
  Future<void> _scan() async {
    if (!await ensureBluetoothReady(context, ref)) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (!mounted) return;
    setState(() => _checked = true);
    await ref.read(pairingControllerProvider(widget.type).notifier).start();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final PairingState pairing = ref.watch(
      pairingControllerProvider(widget.type),
    );

    // Popping is a side effect of reaching `paired`, so it belongs in a
    // listener rather than in build, which can run more than once per state.
    ref.listen<PairingState>(pairingControllerProvider(widget.type), (
      PairingState? previous,
      PairingState next,
    ) {
      final ApiDevice? paired = next.paired;
      if (paired != null && previous?.paired == null && mounted) {
        Navigator.of(context).pop(paired);
      }
    });

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.devicesPairAction(deviceLabel(strings, widget.type)),
        showBackButton: true,
      ),
      body: RlPageWidth(
        child: _checked
            ? _ScanBody(state: pairing, type: widget.type)
            : const SizedBox.shrink(),
      ),
    );
  }
}

class _ScanBody extends ConsumerWidget {
  const _ScanBody({required this.state, required this.type});

  final PairingState state;
  final ApiDeviceType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final PairingController controller = ref.read(
      pairingControllerProvider(type).notifier,
    );
    final bool busy =
        state.stage == PairingStage.connecting ||
        state.stage == PairingStage.registering;
    // Rescanning is offered only once the window has actually closed. While a
    // scan is live the button would either restart one that is already running
    // or, worse, read as the only way to make anything happen — which is what
    // an indicator that never stops moving invites.
    final bool scanOver = state.stage == PairingStage.idle;
    // Held back until the known names have had their chance: a paddock's worth
    // of earbuds is a poor first answer.
    final bool offersShowAll = type == ApiDeviceType.veepeak && !state.showAll;
    final bool canShowAll =
        offersShowAll && !busy && (scanOver || state.found.isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (state.failure != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.md,
              AppSpacing.gutter,
              0,
            ),
            child: RlNotice(message: state.failure!.describe(strings)),
          ),

        _ScanStatus(state: state),

        Expanded(
          child: state.found.isEmpty
              ? RlEmptyState(
                  icon: Icons.bluetooth_searching_rounded,
                  title: scanOver
                      ? strings.pairingNoDevicesTitle
                      : strings.pairingSearchingTitle,
                  message: scanOver
                      ? strings.pairingNoDevicesBody
                      : strings.pairingSearchingBody,
                  reserveTitle: scanOver
                      ? strings.pairingSearchingTitle
                      : strings.pairingNoDevicesTitle,
                  reserveMessage: scanOver
                      ? strings.pairingSearchingBody
                      : strings.pairingNoDevicesBody,
                  actionLabel: strings.pairingRescanAction,
                  onAction: scanOver ? () => _rescan(context, ref) : null,
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gutter,
                  ),
                  children: <Widget>[
                    RlCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: <Widget>[
                          for (
                            int i = 0;
                            i < state.found.length;
                            i++
                          ) ...<Widget>[
                            if (i > 0)
                              Divider(
                                height: 1,
                                indent: AppSpacing.gutter,
                                color: context.palette.hairline,
                              ),
                            RlEntrance(
                              key: ValueKey<String>(state.found[i].platformId),
                              index: i,
                              child: _FoundRow(
                                device: state.found[i],
                                // Every row is disabled while one is
                                // connecting: two links opening at once is how
                                // a BLE stack ends up refusing both.
                                onTap: busy
                                    ? null
                                    : () => controller.pair(state.found[i]),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (canShowAll) _ShowAll(onShowAll: () => _showAll(ref)),
                  ],
                ),
        ),

        // Laid out from the start so the empty state above it does not jump
        // when the scan ends.
        if (offersShowAll && state.found.isEmpty)
          Visibility.maintain(
            visible: canShowAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
              ),
              child: _ShowAll(onShowAll: () => _showAll(ref)),
            ),
          ),

        if (scanOver && state.found.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            child: RlButton(
              label: strings.pairingRescanAction,
              variant: RlButtonVariant.ghost,
              onPressed: () => _rescan(context, ref),
            ),
          ),
      ],
    );
  }

  void _showAll(WidgetRef ref) =>
      unawaited(ref.read(pairingControllerProvider(type).notifier).showAll());

  /// Checked again here, because the radio can be switched off while this
  /// screen is open and a scan that cannot run would otherwise report itself
  /// as simply having found nothing.
  Future<void> _rescan(BuildContext context, WidgetRef ref) async {
    if (!await ensureBluetoothReady(context, ref)) return;
    await ref.read(pairingControllerProvider(type).notifier).rescan();
  }
}

/// The way past the list of known names.
class _ShowAll extends StatelessWidget {
  const _ShowAll({required this.onShowAll});

  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Text(
              strings.pairingShowAllHint,
              style: context.typography.bodySmall?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          RlButton(
            label: strings.pairingShowAllAction,
            variant: RlButtonVariant.secondary,
            onPressed: onShowAll,
          ),
        ],
      ),
    );
  }
}

/// What the radio is doing, in one line.
///
/// The dots are the point: a scan runs for twelve seconds and a connect for
/// rather longer, and without something moving there is no way to tell a live
/// scan from one that finished — or hung — while the driver was looking at the
/// device in their hand. When the window closes the dots go with it, which is
/// what makes "Scan finished" believable.
class _ScanStatus extends StatelessWidget {
  const _ScanStatus({required this.state});

  final PairingState state;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final bool working = state.stage != PairingStage.idle;

    final String label = switch (state.stage) {
      PairingStage.connecting || PairingStage.registering =>
        strings.pairingConnectingLabel(state.connectingTo?.displayName ?? ''),
      PairingStage.idle => strings.pairingScanDoneLabel,
      _ => strings.pairingScanningLabel,
    };

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      child: Row(
        children: <Widget>[
          Flexible(
            child: Text(
              label,
              style: context.typography.labelMedium?.copyWith(
                color: working ? context.palette.ink : context.palette.inkMuted,
              ),
            ),
          ),
          if (working) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            const RlActivityDots(),
          ],
        ],
      ),
    );
  }
}

/// One device in the scan: its name, how loud it is, and bars to say so.
///
/// No chevron and no leading mark. Every row on this screen is a Bluetooth
/// device and does the same thing when pressed, so neither says anything.
class _FoundRow extends StatelessWidget {
  const _FoundRow({required this.device, required this.onTap});

  final DiscoveredDevice device;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final String signal = strings.pairingSignalLabel(device.rssi);

    return RlPressable(
      onPressed: onTap,
      scale: 0.995,
      highlight: context.palette.ink.withValues(alpha: 0.04),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    device.displayName,
                    style: context.typography.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    signal,
                    style: context.typography.bodySmall?.copyWith(
                      color: context.palette.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            RlSignalStrength.fromRssi(device.rssi, semanticLabel: signal),
          ],
        ),
      ),
    );
  }
}
