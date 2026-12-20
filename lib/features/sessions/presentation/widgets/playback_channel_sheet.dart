import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_glass.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_radio_mark.dart';
import '../../../../widgets/rl_segmented.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/playback_channel.dart';
import '../../application/playback_channels_controller.dart';

/// The Display sheet: what colours the map, and which graphs sit under it in
/// what order. Shared by lap playback and drive replay.
///
/// Two tabs because they are two halves of the screen. The map and the graphs
/// used to be set from one long list, and a driver had to read the whole thing
/// to find the half they meant. The sheet stays open while toggling, so
/// comparing two traces does not mean reopening it between each one.
Future<void> showPlaybackChannelSheet({
  required BuildContext context,
  required List<PlaybackChannel> available,
  bool forLap = true,
}) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) =>
        PlaybackDisplaySheet(available: available, forLap: forLap),
  );
}

class PlaybackDisplaySheet extends StatefulWidget {
  const PlaybackDisplaySheet({
    required this.available,
    required this.forLap,
    super.key,
  });

  final List<PlaybackChannel> available;

  /// False for a whole lap-less drive. Its map has no mini-sector timing to
  /// fall back on, and its trace never carries engine channels, so the
  /// "pair an adapter" note would be wrong even when one was paired.
  final bool forLap;

  @override
  State<PlaybackDisplaySheet> createState() => _PlaybackDisplaySheetState();
}

class _PlaybackDisplaySheetState extends State<PlaybackDisplaySheet> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final MediaQueryData media = MediaQuery.of(context);

    // Taller than the route allows, so the sheet is clamped to full height
    // under the status bar whatever the tab holds.
    return SizedBox(
      height: media.size.height,
      child: RlGlass(
        sheet: true,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm + AppSpacing.xxs,
            AppSpacing.lg,
            math.max(AppSpacing.lg, AppSpacing.sm + media.padding.bottom),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 5,
                  decoration: BoxDecoration(
                    color: palette.ink.withValues(alpha: 0.25),
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadii.xs + 1),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Semantics(
                header: true,
                child: Text(
                  strings.playbackDisplayTitle,
                  textAlign: TextAlign.center,
                  style: context.typography.titleLarge?.copyWith(
                    fontSize: 20,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              RlSegmented(
                segments: <RlSegment>[
                  RlSegment(label: strings.playbackTabMap),
                  RlSegment(label: strings.playbackTabGraph),
                ],
                selectedIndex: _tab,
                onSelected: (int index) => setState(() => _tab = index),
              ),
              const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
              Expanded(
                child: _tab == 0
                    ? _MapTab(
                        available: widget.available,
                        forLap: widget.forLap,
                      )
                    : _GraphTab(
                        available: widget.available,
                        forLap: widget.forLap,
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              RlButton(
                label: strings.actionDone,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapTab extends ConsumerWidget {
  const _MapTab({required this.available, required this.forLap});

  final List<PlaybackChannel> available;
  final bool forLap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String? mapChannel = ref.watch(playbackMapChannelProvider);
    final PlaybackChannelsController controller = ref.read(
      playbackChannelsControllerProvider.notifier,
    );

    // A drive leads with what it can colour by and ends on Off; a lap leads
    // with its own timing, which is what the map shows when nothing else does.
    final List<_MapOption> options = <_MapOption>[
      if (forLap)
        _MapOption(
          id: null,
          label: strings.lapPlaybackMapNone,
          ramp: <Color>[palette.timerAhead, palette.timerBehind],
        ),
      for (final PlaybackChannel channel in _overlayOrder(available))
        _MapOption(
          id: channel.id,
          label: channel.label,
          ramp: <Color>[palette.channelRampCool, palette.channelRampHot],
        ),
      if (!forLap) _MapOption(id: null, label: strings.freeDriveMapNone),
    ];

    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        _GroupHeader(label: strings.playbackMapColourBy),
        _Group(
          children: <Widget>[
            for (int i = 0; i < options.length; i++)
              _Rule(
                show: i < options.length - 1,
                child: RlPressable(
                  onPressed: () => controller.setMapChannel(options[i].id),
                  scale: 0.99,
                  highlightRadius: AppRadii.lg,
                  child: SizedBox(
                    height: 52,
                    child: Row(
                      children: <Widget>[
                        RlRadioMark(selected: mapChannel == options[i].id),
                        const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
                        Expanded(
                          child: Text(
                            options[i].label,
                            style: context.typography.bodyLarge,
                          ),
                        ),
                        if (options[i].ramp != null)
                          _Ramp(colors: options[i].ramp!),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  static List<PlaybackChannel> _overlayOrder(List<PlaybackChannel> available) {
    const List<String> first = <String>[
      PlaybackChannel.speedId,
      PlaybackChannel.lateralGId,
      PlaybackChannel.longitudinalGId,
    ];
    return <PlaybackChannel>[
      for (final String id in first)
        ...available.where((PlaybackChannel c) => c.id == id),
      ...available.where((PlaybackChannel c) => !first.contains(c.id)),
    ];
  }
}

@immutable
class _MapOption {
  const _MapOption({required this.id, required this.label, this.ramp});

  final String? id;
  final String label;

  /// The colours the map line runs between, previewed beside the name.
  final List<Color>? ramp;
}

class _Ramp extends StatelessWidget {
  const _Ramp({required this.colors});

  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 6,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xs + 1)),
        gradient: LinearGradient(colors: colors),
      ),
    );
  }
}

class _GraphTab extends ConsumerStatefulWidget {
  const _GraphTab({required this.available, required this.forLap});

  final List<PlaybackChannel> available;
  final bool forLap;

  @override
  ConsumerState<_GraphTab> createState() => _GraphTabState();
}

class _GraphTabState extends ConsumerState<_GraphTab> {
  /// Shown only after a refused tap. Standing copy explaining the cap would be
  /// read once and then ignored; the note that answers "why did nothing
  /// happen" has to arrive at the moment nothing happened.
  bool _refused = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final List<String> selectedIds = ref.watch(
      playbackChannelsControllerProvider,
    );
    final PlaybackChannelsController controller = ref.read(
      playbackChannelsControllerProvider.notifier,
    );

    final List<PlaybackChannel> shown = <PlaybackChannel>[
      for (final String id in selectedIds)
        ...widget.available.where((PlaybackChannel c) => c.id == id),
    ];
    final List<PlaybackChannel> more = <PlaybackChannel>[
      for (final PlaybackChannel channel in widget.available)
        if (!selectedIds.contains(channel.id)) channel,
    ];
    final bool full = shown.length >= PlaybackChannel.maxSelected;
    final List<String> missing = <String>[
      if (!widget.forLap)
        for (final PlaybackChannel channel in PlaybackChannel.builtIns)
          if (!widget.available.any((PlaybackChannel c) => c.id == channel.id))
            channel.label,
    ];
    final bool noEngine =
        widget.forLap &&
        !widget.available.any((PlaybackChannel c) => !c.isBuiltIn);

    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (final PlaybackPreset preset in PlaybackPreset.all)
              if (preset.isAvailableIn(widget.available))
                RlChip(
                  label: _presetLabel(strings, preset),
                  selected: controller.matches(preset),
                  onTap: () {
                    setState(() => _refused = false);
                    controller.applyPreset(preset, widget.available);
                  },
                ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
        _GroupHeader(
          label: strings.playbackGraphsShown,
          trailing: strings.freeDriveChannelCount(
            shown.length,
            PlaybackChannel.maxSelected,
          ),
          trailingStrong: full,
        ),
        if (_refused) ...<Widget>[
          RlNotice(
            message: strings.lapPlaybackChannelsFull,
            tone: RlNoticeTone.info,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (shown.isNotEmpty)
          _Group(
            padding: const EdgeInsets.only(left: AppSpacing.xs),
            children: <Widget>[
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                proxyDecorator:
                    (Widget child, int index, Animation<double> animation) =>
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette.surfaceRaised,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(AppRadii.lg),
                            ),
                          ),
                          child: child,
                        ),
                onReorderItem: (int from, int to) {
                  final List<String> order = <String>[
                    for (final PlaybackChannel c in shown) c.id,
                  ];
                  order.insert(to, order.removeAt(from));
                  controller.reorder(order);
                },
                children: <Widget>[
                  for (int i = 0; i < shown.length; i++)
                    _ShownRow(
                      key: ValueKey<String>(shown[i].id),
                      index: i,
                      channel: shown[i],
                      color: widget.forLap
                          ? palette.channelSeries[i %
                                palette.channelSeries.length]
                          : driveChannelColor(palette, shown[i].id),
                      isLast: i == shown.length - 1,
                      onHide: () => _toggle(controller, shown[i]),
                    ),
                ],
              ),
            ],
          ),
        if (more.isNotEmpty) ...<Widget>[
          _GroupHeader(
            label: strings.playbackGraphsMore,
            top: AppSpacing.xl - AppSpacing.xxs,
          ),
          _Group(
            children: <Widget>[
              for (int i = 0; i < more.length; i++)
                _MoreRow(
                  channel: more[i],
                  dimmed: full,
                  isLast: i == more.length - 1,
                  onTap: () => _toggle(controller, more[i]),
                ),
            ],
          ),
        ],
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
              0,
            ),
            child: Text(
              strings.playbackNotRecorded(missing.join(', ')),
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
        if (noEngine) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlNotice(
            message: strings.lapPlaybackNoEngine,
            tone: RlNoticeTone.info,
          ),
        ],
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

  static String _presetLabel(AppStrings strings, PlaybackPreset preset) {
    return switch (preset.id) {
      PlaybackPreset.handlingId => strings.lapPlaybackPresetHandling,
      PlaybackPreset.powerId => strings.lapPlaybackPresetPower,
      PlaybackPreset.effortId => strings.lapPlaybackPresetEffort,
      _ => strings.lapPlaybackPresetTemperatures,
    };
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

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.label,
    this.trailing,
    this.trailingStrong = false,
    this.top = 0,
  });

  final String label;
  final String? trailing;
  final bool trailingStrong;
  final double top;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xs,
        top,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                label.toUpperCase(),
                style: context.typography.labelMedium?.copyWith(
                  fontSize: 13,
                  letterSpacing: 0.4,
                  color: palette.inkMuted,
                ),
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: context.typography.bodySmall?.copyWith(
                color: trailingStrong ? palette.ink : palette.inkMuted,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

/// One group of rows. Plain on the sheet: the Map and Graph switch is the
/// only glass here, so it reads as the control that changes the page.
class _Group extends StatelessWidget {
  const _Group({
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
  });

  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ShownRow extends StatelessWidget {
  const _ShownRow({
    required this.index,
    required this.channel,
    required this.color,
    required this.isLast,
    required this.onHide,
    super.key,
  });

  final int index;
  final PlaybackChannel channel;
  final Color color;
  final bool isLast;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return _Rule(
      show: !isLast,
      child: SizedBox(
        height: 52,
        child: Row(
          children: <Widget>[
            RlPressable(
              onPressed: onHide,
              semanticLabel: strings.playbackHideChannel(channel.label),
              highlightRadius: AppRadii.sm,
              child: _Box(color: color),
            ),
            const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
            Expanded(
              child: Text(channel.label, style: context.typography.bodyLarge),
            ),
            if (channel.unit.isNotEmpty)
              Text(
                channel.unit,
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: strings.playbackMoveChannel(channel.label),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: RlGlyph(
                      RlGlyphs.grip,
                      size: 18,
                      color: palette.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({
    required this.channel,
    required this.dimmed,
    required this.isLast,
    required this.onTap,
  });

  final PlaybackChannel channel;

  /// The plot is full. Still tappable, so the refusal can say why.
  final bool dimmed;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return _Rule(
      show: !isLast,
      child: RlPressable(
        onPressed: onTap,
        scale: 0.99,
        highlightRadius: AppRadii.lg,
        child: Opacity(
          opacity: dimmed ? 0.45 : 1,
          child: SizedBox(
            height: 52,
            child: Row(
              children: <Widget>[
                const _Box(),
                const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
                Expanded(
                  child: Text(
                    channel.label,
                    style: context.typography.bodyLarge,
                  ),
                ),
                if (channel.unit.isNotEmpty)
                  Text(
                    channel.unit,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The checkbox. Filled in the graph's own colour when shown, so the sheet
/// doubles as the legend.
class _Box extends StatelessWidget {
  const _Box({this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color? fill = color;
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm + 1)),
        border: fill == null
            ? Border.all(color: palette.hairline, width: 2)
            : null,
      ),
      child: fill == null
          ? null
          : RlGlyph(
              RlGlyphs.check,
              size: 14,
              strokeWidth: 3,
              color: palette.canvas,
            ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!show) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.palette.hairline)),
      ),
      child: child,
    );
  }
}
