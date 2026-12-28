import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/obd/obd_channel.dart';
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
import '../../../widgets/rl_scaffold.dart';
import '../application/obd_channels_controller.dart';
import '../application/obd_preview.dart';
import 'widgets/obd_channel_sheet.dart';

/// Which engine channels a session polls.
///
/// A level below [ObdScreen], which owns the adapter itself. This screen is
/// only the list, because the list is long and editable while the adapter is
/// one line of status — stacking them put thirty switches between a driver and
/// the three rows that would wake the box in the footwell.
///
/// It stays live with nothing connected, deliberately. Channels are chosen in
/// the paddock and applied to the *next* session, so an editor that went inert
/// without an adapter would be unusable at exactly the moment it is most likely
/// to be opened.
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
    final ObdChannelsState state = ref.watch(obdChannelsControllerProvider);
    final ObdChannelsController controller = ref.read(
      obdChannelsControllerProvider.notifier,
    );

    // Absent while nothing is connected, which is most of the time — every row
    // then falls back to offering a one-shot test instead of a live figure.
    final ObdSnapshot? live = ref
        .watch(obdPreviewProvider)
        .whenOrNull(data: (ObdSnapshot snapshot) => snapshot);
    final Map<String, double> readings =
        live?.values ?? const <String, double>{};

    Widget row(ObdChannel channel, {required bool custom}) => _ChannelRow(
      channel: channel,
      isSelected: custom || state.isSelected(channel),
      isRetired: state.isRetired(channel),
      isSkipped: live?.skipped.contains(channel.name) ?? false,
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
              RlSectionHeader(label: strings.obdChannelsStandard),
              _ChannelCard(
                rows: <Widget>[
                  for (final ObdChannel channel in state.catalogue)
                    row(channel, custom: false),
                ],
              ),
              for (final ObdChannelGroup group
                  in state.vehicleGroups) ...<Widget>[
                RlSectionHeader(label: group.name),
                _ChannelCard(
                  rows: <Widget>[
                    for (final ObdChannel channel in group.channels)
                      row(channel, custom: false),
                  ],
                ),
              ],
              if (state.custom.isNotEmpty) ...<Widget>[
                RlSectionHeader(label: strings.obdChannelsCustom),
                _ChannelCard(
                  rows: <Widget>[
                    for (final ObdChannel channel in state.custom)
                      row(channel, custom: true),
                  ],
                ),
              ],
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
        return ' ${_ChannelRow.displayUnit(channel.unit)}';
      }
    }
    return '';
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
    required this.isSkipped,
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

  /// The adapter reads one channel at a time, so this one is left out.
  final bool isSkipped;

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

  /// Adapters report temperatures as a bare "C" or "F".
  static String displayUnit(String unit) => switch (unit) {
    'C' => '°C',
    'F' => '°F',
    _ => unit,
  };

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
            : strings.obdChannelReading(
                formatReading(reading),
                displayUnit(channel.unit),
              ),
        style: AppTypography.numeric(
          size: 15,
          color: palette.ink,
          weight: FontWeight.w600,
        ),
        maxLines: 1,
      );
    } else if (isSelected && isSkipped) {
      trailing = Text(
        strings.obdChannelsSkipped,
        style: context.typography.labelSmall?.copyWith(color: palette.inkFaint),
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
                          : displayUnit(channel.unit),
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
            // Sized to its content: a Flexible here split the row evenly with
            // the name, truncating it and leaving the toggles out of line.
            if (trailing != null) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              trailing,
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
