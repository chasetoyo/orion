import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/obd/obd_channel.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/obd/obd_snapshot.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_fab.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_readout_tile.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_status_dot.dart';
import '../../devices/application/device_navigation.dart';
import '../../devices/presentation/widgets/device_actions.dart';
import '../../devices/presentation/widgets/device_card.dart';
import '../../lap_timer/application/session_readiness.dart';
import '../../lap_timer/presentation/widgets/ready_tile.dart';
import '../application/obd_channels_controller.dart';
import '../application/obd_preview.dart';
import 'widgets/obd_channel_sheet.dart';

/// The OBD-II end of a session: the adapter, and which engine channels it is
/// asked for.
///
/// The adapter comes first because it decides whether anything below it will
/// produce a column at all — a driver looking at five switches wants to know
/// the box in the footwell is awake before they start reasoning about which
/// PIDs to spend its bandwidth on. Directly under it sit the actions the
/// devices tab used to own for this adapter: reach it, read it, unpair it — or,
/// with nothing paired, pair one.
///
/// The list stays live with nothing connected, deliberately. Channels are
/// chosen in the paddock and applied to the *next* session, so an editor that
/// went inert without an adapter would be unusable at exactly the moment it is
/// most likely to be opened.
class ObdChannelsScreen extends ConsumerWidget {
  const ObdChannelsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const ObdChannelsScreen());

  Future<void> _addCustom(BuildContext context, WidgetRef ref) async {
    final ObdChannel? channel = await showObdChannelSheet(context: context);
    if (channel == null) return;
    await ref
        .read(obdChannelsControllerProvider.notifier)
        .upsertCustom(channel);
  }

  Future<void> _editCustom(
    BuildContext context,
    WidgetRef ref,
    ObdChannel existing,
  ) async {
    final ObdChannel? edited = await showObdChannelSheet(
      context: context,
      existing: existing,
    );
    if (edited == null) return;
    await ref
        .read(obdChannelsControllerProvider.notifier)
        .upsertCustom(edited, replacing: existing.name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ObdChannelsState state = ref.watch(obdChannelsControllerProvider);
    final ObdChannelsController controller = ref.read(
      obdChannelsControllerProvider.notifier,
    );

    // Absent while nothing is connected, which is most of the time — every row
    // then falls back to offering a one-shot test instead of a live figure.
    final Map<String, double> readings =
        ref
            .watch(obdPreviewProvider)
            .whenOrNull(data: (ObdSnapshot snapshot) => snapshot.values) ??
        const <String, double>{};

    Widget row(ObdChannel channel, {required bool custom}) => _ChannelRow(
      channel: channel,
      isSelected: custom || state.isSelected(channel),
      isRetired: state.isRetired(channel),
      isTesting: state.testing == channel.name,
      reading: readings[channel.name],
      onToggle: () => custom
          ? controller.removeCustom(channel)
          : controller.toggle(channel),
      onTest: () => controller.test(channel),
      onEdit: custom ? () => _editCustom(context, ref, channel) : null,
    );

    return RlScaffold(
      appBar: RlAppBar(title: strings.obdChannelsTitle, showBackButton: true),
      body: RlFabLayer(
        fab: RlFab(
          icon: Icons.add_rounded,
          semanticLabel: strings.obdChannelsAdd,
          onPressed: () => _addCustom(context, ref),
        ),
        child: RlPageWidth(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.xs,
              AppSpacing.gutter,
              AppSpacing.xxl,
            ),
            children: <Widget>[
              _AdapterCard(state: state),
              const SizedBox(height: AppSpacing.lg),
              // The same treatment the GPS screen gives its RaceBox: with an
              // adapter paired, everything a driver can do about it; with none,
              // the one thing they can. The channel list stays below either
              // way — it is chosen in the paddock and applied to the next
              // session, so it must not go inert for want of hardware.
              const _AdapterActions(),
              if (state.reading != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                RlNotice(
                  message: strings.obdChannelTestReading(
                    state.reading!.value.toStringAsFixed(2),
                    _unitSuffix(state, state.reading!.name),
                  ),
                  tone: RlNoticeTone.success,
                ),
              ],
              if (state.failure != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                RlNotice(message: state.failure!.describe(strings)),
              ],
              if (state.selected.isEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                RlNotice(message: strings.obdChannelsEmptyBody),
              ],
              if (state.retired.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                // The rows carry a two-word marker; the sentence explaining it
                // goes here, where there is room for it.
                RlNotice(
                  message: strings.obdChannelsRetiredHint,
                  tone: RlNoticeTone.info,
                ),
              ],
              RlSectionHeader(label: strings.obdChannelsStandard),
              _ChannelCard(
                rows: <Widget>[
                  for (final ObdChannel channel in state.catalogue)
                    row(channel, custom: false),
                ],
              ),
              if (state.custom.isNotEmpty) ...<Widget>[
                RlSectionHeader(label: strings.obdChannelsCustom),
                _ChannelCard(
                  rows: <Widget>[
                    for (final ObdChannel channel in state.custom)
                      row(channel, custom: true),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text(
                strings.obdChannelsIntro,
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkFaint,
                ),
              ),
              // Clearance for the floating add button, which otherwise sits on
              // top of the last row it is meant to add a sibling for.
              const SizedBox(height: AppSpacing.xxxl),
            ],
          ),
        ),
      ),
    );
  }

  static String _unitSuffix(ObdChannelsState state, String name) {
    for (final ObdChannel channel in <ObdChannel>[
      ...state.selected,
      ...state.catalogue,
    ]) {
      if (channel.name == name && channel.unit.isNotEmpty) {
        return ' ${channel.unit}';
      }
    }
    return '';
  }
}

/// Reach the adapter, read it, unpair it — or pair the first one.
///
/// A button rather than the GPS screen's full empty state: the card above has
/// already said "No adapter paired", and the channel list below is deliberately
/// usable without one, so an empty state here would be pushing a working screen
/// off the bottom to repeat something already on it.
class _AdapterActions extends ConsumerWidget {
  const _AdapterActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    if (ref.watch(pairedObdAdapterProvider) != null) {
      return const Padding(
        padding: EdgeInsets.only(bottom: AppSpacing.md),
        child: PairedDeviceActions(type: ApiDeviceType.veepeak),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: RlButton(
        label: strings.devicesPairAction(
          DeviceCard.typeLabel(strings, ApiDeviceType.veepeak),
        ),
        variant: RlButtonVariant.secondary,
        onPressed: () => pairDeviceOfType(context, ref, ApiDeviceType.veepeak),
      ),
    );
  }
}

/// The adapter, and what it is worth to the list below it.
///
/// Two figures rather than a paragraph: the voltage-or-charge the hardware
/// volunteers, and how much of the available bandwidth the driver has spent.
/// "3/5" is the number that actually changes behaviour here — every channel
/// switched on is one the others wait behind.
class _AdapterCard extends ConsumerWidget {
  const _AdapterCard({required this.state});

  final ObdChannelsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ReadySlot vehicle = ref.watch(sessionReadinessProvider).vehicle;

    final Color tone = readySlotTone(palette, vehicle);
    final String status = switch (vehicle.state) {
      ReadySlotState.ready => strings.devicesStatusConnected,
      ReadySlotState.connecting ||
      ReadySlotState.acquiring => strings.devicesStatusConnecting,
      ReadySlotState.blocked ||
      ReadySlotState.absent => strings.obdAdapterNotConnected,
    };

    final int total = state.catalogue.length + state.custom.length;

    return RlCard(
      variant: RlCardVariant.panel,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.surfaceRaised,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.lg),
                  ),
                ),
                child: Icon(
                  Icons.directions_car_rounded,
                  size: 20,
                  color: palette.ink,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      vehicle.isPaired
                          ? DeviceCard.typeLabel(strings, vehicle.type)
                          : strings.obdAdapterNotPaired,
                      style: context.typography.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: <Widget>[
                        RlStatusDot(
                          color: tone,
                          size: 6,
                          pulsing: vehicle.isWorking,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            status.toUpperCase(),
                            style: context.typography.labelSmall?.copyWith(
                              color: tone,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: <Widget>[
              Expanded(
                child: RlReadoutTile(
                  // Sparse by design: an ELM327 is powered by the car and has
                  // nothing to report, so the dash here means "does not say"
                  // rather than "flat".
                  value: switch (vehicle.battery?.percent) {
                    null => strings.gpsValueUnknown,
                    final int percent => strings.devicesBatteryPercent(percent),
                  },
                  label: strings.devicesBatteryLabel,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: RlReadoutTile(
                  value: strings.obdChannelsOnValue(
                    state.selected.length,
                    total,
                  ),
                  label: strings.obdChannelsOnLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A panel of switch rows, ruled between rather than boxed each.
class _ChannelCard extends StatelessWidget {
  const _ChannelCard({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlCard(
      variant: RlCardVariant.panel,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (int index, Widget row) in rows.indexed) ...<Widget>[
            if (index > 0) Divider(color: palette.hairline, height: 1),
            row,
          ],
        ],
      ),
    );
  }
}

/// One channel: what it is, what it costs, and what it is producing.
///
/// The trailing slot is one thing at a time, in order of how much it tells the
/// driver — a live figure if the adapter is answering, the car's refusal if it
/// gave one, and otherwise the offer to go and ask once. A row that showed all
/// three would be three ways of saying the same thing in a 52pt strip.
class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.channel,
    required this.isSelected,
    required this.isRetired,
    required this.isTesting,
    required this.reading,
    required this.onToggle,
    required this.onTest,
    this.onEdit,
  });

  final ObdChannel channel;
  final bool isSelected;

  /// The car refused this one, so the column it produces will be empty. Said
  /// here because the alternative is discovering it in the exported file.
  final bool isRetired;

  final bool isTesting;

  /// The adapter's latest value for this channel, when one is connected.
  final double? reading;

  final VoidCallback onToggle;
  final VoidCallback onTest;

  /// Non-null only for a hand-entered channel — a standard one has nothing
  /// worth editing, and letting its scale be changed would leave the name
  /// describing something it no longer is.
  final VoidCallback? onEdit;

  /// Enough precision to see a needle move, never enough to imply the adapter
  /// resolves more than it does. A coolant temperature reads 91, a lambda
  /// reads 0.98, and neither shifts width as it ticks.
  static String formatReading(double value) {
    final double magnitude = value.abs();
    if (magnitude >= 100) return value.toStringAsFixed(0);
    if (magnitude >= 10) return value.toStringAsFixed(1);
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? reading = this.reading;

    final Widget? trailing;
    if (isSelected && reading != null) {
      trailing = Text(
        channel.unit.isEmpty
            ? formatReading(reading)
            : strings.obdChannelReading(formatReading(reading), channel.unit),
        style: AppTypography.numeric(
          size: 15,
          color: palette.ink,
          weight: FontWeight.w600,
        ),
        maxLines: 1,
      );
    } else if (isRetired) {
      trailing = Text(
        strings.obdChannelsRetired,
        style: context.typography.labelSmall?.copyWith(color: palette.danger),
        maxLines: 1,
      );
    } else if (isSelected) {
      trailing = RlButton(
        label: strings.obdChannelTest,
        variant: RlButtonVariant.ghost,
        size: RlButtonSize.compact,
        expand: false,
        isBusy: isTesting,
        onPressed: onTest,
      );
    } else {
      trailing = null;
    }

    return RlPressable(
      onPressed: onToggle,
      scale: 0.99,
      highlight: palette.ink.withValues(alpha: 0.04),
      semanticLabel: channel.name,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    channel.name,
                    style: context.typography.bodyLarge?.copyWith(
                      color: isSelected ? palette.ink : palette.inkFaint,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    strings.obdChannelDetail(
                      channel.requestHex,
                      channel.unit.isEmpty
                          ? strings.gpsValueUnknown
                          : channel.unit,
                    ),
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: trailing),
            ],
            if (onEdit case final VoidCallback edit) ...<Widget>[
              const SizedBox(width: AppSpacing.xs),
              RlIconButton.plain(
                icon: Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: palette.inkFaint,
                ),
                semanticLabel: strings.obdChannelEdit(channel.name),
                onPressed: edit,
              ),
            ],
            const SizedBox(width: AppSpacing.sm),
            // The row already announces itself as a toggle; a nested switch
            // would read the channel's name out a second time.
            ExcludeSemantics(
              child: Switch.adaptive(
                value: isSelected,
                onChanged: (bool _) => onToggle(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
