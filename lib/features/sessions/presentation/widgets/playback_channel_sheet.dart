import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_notice.dart';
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
}) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) =>
        _PlaybackChannelSheet(available: available),
  );
}

class _PlaybackChannelSheet extends ConsumerWidget {
  const _PlaybackChannelSheet({required this.available});

  final List<PlaybackChannel> available;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<String> selected = ref.watch(playbackChannelsControllerProvider);
    final String? mapChannel = ref.watch(playbackMapChannelProvider);
    final PlaybackChannelsController controller = ref.read(
      playbackChannelsControllerProvider.notifier,
    );

    final List<PlaybackChannel> engine = <PlaybackChannel>[
      for (final PlaybackChannel channel in available)
        if (!channel.isBuiltIn) channel,
    ];

    return RlSheet(
      title: strings.lapPlaybackChannelsTitle,
      children: <Widget>[
        RlSectionHeader(label: strings.lapPlaybackChannelsGraph),
        for (final PlaybackChannel channel in PlaybackChannel.builtIns)
          _ChannelToggle(
            channel: channel,
            // Colour-matched to the trace, so the sheet doubles as the legend.
            color: _colorFor(palette, selected, channel),
            isSelected: selected.contains(channel.id),
            onTap: () => controller.toggle(channel, available),
          ),
        if (engine.isEmpty) ...<Widget>[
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
              onTap: () => controller.toggle(channel, available),
            ),

        RlSectionHeader(label: strings.lapPlaybackChannelsMap),
        RlListRow(
          label: strings.lapPlaybackMapNone,
          trailing: _Mark(isSelected: mapChannel == null),
          onTap: () => controller.setMapChannel(null),
        ),
        for (final PlaybackChannel channel in available)
          RlListRow(
            label: channel.label,
            trailing: _Mark(isSelected: mapChannel == channel.id),
            onTap: () => controller.setMapChannel(channel.id),
          ),
      ],
    );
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
