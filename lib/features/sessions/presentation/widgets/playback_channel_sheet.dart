import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/playback_channel.dart';
import '../../application/playback_channels_controller.dart';

/// Picks which channels the graph plots and which one paints the map line.
///
/// A sheet, per the no-dialogs rule, and it stays open while toggling: a driver
/// comparing two traces should not have to reopen it between each one.
Future<void> showPlaybackChannelSheet({
  required BuildContext context,
  required List<PlaybackChannel> available,
  bool forLap = true,
}) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) =>
        _PlaybackChannelSheet(available: available, forLap: forLap),
  );
}

class _PlaybackChannelSheet extends ConsumerStatefulWidget {
  const _PlaybackChannelSheet({required this.available, required this.forLap});

  final List<PlaybackChannel> available;

  /// False for a whole lap-less drive. Its map has no mini-sector timing to
  /// fall back on, and its trace never carries engine channels, so the
  /// "pair an adapter" note would be wrong even when one was paired.
  final bool forLap;

  @override
  ConsumerState<_PlaybackChannelSheet> createState() =>
      _PlaybackChannelSheetState();
}

class _PlaybackChannelSheetState extends ConsumerState<_PlaybackChannelSheet> {
  /// Shown only after a refused tap. Standing copy explaining the cap would be
  /// read once and then ignored; the note that answers "why did nothing
  /// happen" has to arrive at the moment nothing happened.
  bool _refused = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<String> selected = ref.watch(playbackChannelsControllerProvider);
    final String? mapChannel = ref.watch(playbackMapChannelProvider);
    final PlaybackChannelsController controller = ref.read(
      playbackChannelsControllerProvider.notifier,
    );

    final List<PlaybackChannel> engine = <PlaybackChannel>[
      for (final PlaybackChannel channel in widget.available)
        if (!channel.isBuiltIn) channel,
    ];

    if (!widget.forLap) {
      return _driveSheet(context, selected, mapChannel, controller);
    }

    return RlSheet(
      title: strings.lapPlaybackChannelsTitle,
      children: <Widget>[
        RlSectionHeader(label: strings.lapPlaybackPresets),
        for (final PlaybackPreset preset in PlaybackPreset.all)
          _PresetRow(
            label: _presetLabel(strings, preset),
            channels: _presetChannels(preset),
            isSelected: controller.matches(preset),
            isAvailable: preset.isAvailableIn(widget.available),
            onTap: () {
              setState(() => _refused = false);
              controller.applyPreset(preset, widget.available);
            },
          ),

        RlSectionHeader(label: strings.lapPlaybackChannelsCustom),
        Text(
          strings.lapPlaybackChannelsCap,
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_refused) ...<Widget>[
          RlNotice(
            message: strings.lapPlaybackChannelsFull,
            tone: RlNoticeTone.info,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (final PlaybackChannel channel in widget.available)
          if (channel.isBuiltIn)
            _ChannelToggle(
              channel: channel,
              // Colour-matched to the trace, so the sheet doubles as the legend.
              color: _colorFor(palette, selected, channel),
              isSelected: selected.contains(channel.id),
              onTap: () => _toggle(controller, channel),
            ),
        if (engine.isEmpty && widget.forLap) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlNotice(
            message: strings.lapPlaybackNoEngine,
            tone: RlNoticeTone.info,
          ),
        ] else
          for (final PlaybackChannel channel in engine)
            _ChannelToggle(
              channel: channel,
              color: _colorFor(palette, selected, channel),
              isSelected: selected.contains(channel.id),
              onTap: () => _toggle(controller, channel),
            ),

        RlSectionHeader(label: strings.lapPlaybackChannelsMap),
        RlListRow(
          label: widget.forLap
              ? strings.lapPlaybackMapNone
              : strings.freeDriveMapNone,
          trailing: _Mark(isSelected: mapChannel == null),
          onTap: () => controller.setMapChannel(null),
        ),
        for (final PlaybackChannel channel in widget.available)
          RlListRow(
            label: channel.label,
            trailing: _Mark(isSelected: mapChannel == channel.id),
            onTap: () => controller.setMapChannel(channel.id),
          ),
      ],
    );
  }

  /// A drive's sheet: the map overlay first, since a drive has no timing to
  /// paint the line with otherwise, then presets and up to three lanes, each
  /// in its lane's own colour.
  Widget _driveSheet(
    BuildContext context,
    List<String> selected,
    String? mapChannel,
    PlaybackChannelsController controller,
  ) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    const List<String> overlayOrder = <String>[
      PlaybackChannel.speedId,
      PlaybackChannel.lateralGId,
      PlaybackChannel.longitudinalGId,
    ];
    final List<PlaybackChannel> overlays = <PlaybackChannel>[
      for (final String id in overlayOrder)
        ...widget.available.where((PlaybackChannel c) => c.id == id),
      ...widget.available.where(
        (PlaybackChannel c) => !overlayOrder.contains(c.id),
      ),
    ];
    final Set<String> availableIds = <String>{
      for (final PlaybackChannel c in widget.available) c.id,
    };

    return RlSheet(
      title: strings.lapPlaybackChannelsTitle,
      actions: <Widget>[
        RlButton(
          label: strings.actionDone,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      children: <Widget>[
        RlSectionHeader(label: strings.freeDriveMapOverlay),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (final PlaybackChannel channel in overlays)
              RlChip(
                label: channel.label,
                selected: mapChannel == channel.id,
                onTap: () => controller.setMapChannel(channel.id),
              ),
            RlChip(
              label: strings.freeDriveMapNone,
              selected: mapChannel == null,
              onTap: () => controller.setMapChannel(null),
            ),
          ],
        ),
        RlSectionHeader(label: strings.lapPlaybackPresets),
        for (final PlaybackPreset preset in PlaybackPreset.all)
          _PresetRow(
            label: _presetLabel(strings, preset),
            channels: _presetChannels(preset),
            isSelected: controller.matches(preset),
            isAvailable: preset.isAvailableIn(widget.available),
            onTap: () {
              setState(() => _refused = false);
              controller.applyPreset(preset, widget.available);
            },
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            AppSpacing.section,
            AppSpacing.xs,
            AppSpacing.sm + AppSpacing.xxs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    strings.lapPlaybackChannelsCustom,
                    style: context.typography.labelMedium,
                  ),
                ),
              ),
              Text(
                strings.freeDriveChannelCount(
                  selected.where(availableIds.contains).length,
                  PlaybackChannel.maxSelected,
                ),
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ],
          ),
        ),
        if (_refused) ...<Widget>[
          RlNotice(
            message: strings.lapPlaybackChannelsFull,
            tone: RlNoticeTone.info,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (final PlaybackChannel channel in PlaybackChannel.builtIns)
          if (availableIds.contains(channel.id))
            _ChannelToggle(
              channel: channel,
              color: driveChannelColor(palette, channel.id),
              isSelected: selected.contains(channel.id),
              onTap: () => _toggle(controller, channel),
            )
          else
            Opacity(
              opacity: 0.4,
              child: RlListRow(
                label: channel.label,
                value: strings.lapPlaybackPresetUnavailable,
                trailing: const _Mark(isSelected: false),
              ),
            ),
      ],
    );
  }

  Future<void> _toggle(
    PlaybackChannelsController controller,
    PlaybackChannel channel,
  ) async {
    final bool applied = await controller.toggle(channel, widget.available);
    if (!mounted) return;
    setState(() => _refused = !applied);
  }

  /// The preset's channels by their display labels, so a driver can see what
  /// it plots before choosing it.
  String _presetChannels(PlaybackPreset preset) {
    return <String>[
      for (final String id in preset.channelIds)
        widget.available
            .firstWhere(
              (PlaybackChannel channel) => channel.id == id,
              orElse: () => PlaybackChannel(
                id: id,
                label: id,
                unit: '',
                isBuiltIn: false,
              ),
            )
            .label,
    ].join(' · ');
  }

  static String _presetLabel(AppStrings strings, PlaybackPreset preset) {
    return switch (preset.id) {
      PlaybackPreset.handlingId => strings.lapPlaybackPresetHandling,
      PlaybackPreset.powerId => strings.lapPlaybackPresetPower,
      PlaybackPreset.effortId => strings.lapPlaybackPresetEffort,
      _ => strings.lapPlaybackPresetTemperatures,
    };
  }

  /// A selected channel takes its trace colour by position, so the same hue
  /// appears here, on the line and in the readout.
  static Color? _colorFor(
    AppPalette palette,
    List<String> selected,
    PlaybackChannel channel,
  ) {
    final int index = selected.indexOf(channel.id);
    if (index < 0) return null;
    return palette.channelSeries[index % palette.channelSeries.length];
  }
}

/// A channel's colour on a drive replay, wherever it appears: lane, swatch and
/// tick. Fixed per channel rather than per slot, so Speed is the same colour
/// whichever lanes sit beside it.
Color driveChannelColor(AppPalette palette, String channelId) {
  return switch (channelId) {
    PlaybackChannel.speedId => palette.ink,
    PlaybackChannel.longitudinalGId => palette.channelSeries[2],
    PlaybackChannel.lateralGId => palette.channelSeries[0],
    PlaybackChannel.altitudeId => palette.inkMuted,
    _ => palette.channelSeries[1],
  };
}

/// A preset, with the channels it plots spelled out underneath.
///
/// Not an [RlListRow]: the second line is the point of the row, since the
/// names are what tell a driver whether "Power" is the view they want.
class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.label,
    required this.channels,
    required this.isSelected,
    required this.isAvailable,
    required this.onTap,
  });

  final String label;
  final String channels;
  final bool isSelected;
  final bool isAvailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color foreground = isAvailable ? palette.ink : palette.inkFaint;

    return RlPressable(
      onPressed: isAvailable ? onTap : null,
      scale: 0.99,
      highlight: isAvailable ? palette.ink.withValues(alpha: 0.05) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: context.typography.bodyLarge?.copyWith(
                      color: foreground,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    isAvailable
                        ? channels
                        : context.strings.lapPlaybackPresetUnavailable,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            if (isAvailable) _Mark(isSelected: isSelected),
          ],
        ),
      ),
    );
  }
}

class _ChannelToggle extends StatelessWidget {
  const _ChannelToggle({
    required this.channel,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final PlaybackChannel channel;
  final Color? color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RlListRow(
      label: channel.label,
      value: channel.unit.isEmpty ? null : channel.unit,
      trailing: _Mark(isSelected: isSelected, color: color),
      onTap: onTap,
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.isSelected, this.color});

  final bool isSelected;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Icon(
      isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
      size: 22,
      color: isSelected ? (color ?? palette.accent) : palette.inkFaint,
    );
  }
}
