import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_radio_mark.dart';
import '../../../../widgets/rl_segmented.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../../widgets/rl_switch_row.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/playback_channel.dart';
import '../../application/playback_channels_controller.dart';
import '../../application/playback_view_controller.dart';
import 'playback_controls.dart';

/// The graphs' zoom, for a screen that has no control of its own for it.
typedef GraphZoom = ({
  double? windowS,
  double totalS,
  ValueChanged<double?> onChanged,
});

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
  GraphZoom? zoom,
}) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) =>
        PlaybackDisplaySheet(available: available, forLap: forLap, zoom: zoom),
  );
}

class PlaybackDisplaySheet extends ConsumerStatefulWidget {
  const PlaybackDisplaySheet({
    required this.available,
    required this.forLap,
    this.zoom,
    super.key,
  });

  final List<PlaybackChannel> available;

  /// False for a whole lap-less drive. Its map has no mini-sector timing to
  /// fall back on, and its trace never carries engine channels, so the
  /// "pair an adapter" note would be wrong even when one was paired.
  final bool forLap;

  /// As it was when the sheet opened.
  final GraphZoom? zoom;

  @override
  ConsumerState<PlaybackDisplaySheet> createState() =>
      _PlaybackDisplaySheetState();
}

class _PlaybackDisplaySheetState extends ConsumerState<PlaybackDisplaySheet> {
  int _tab = 0;

  /// The custom menu's picks, or null while the main list is up. Nothing is
  /// plotted until Done, so going back leaves the graphs as they were.
  List<String>? _picks;

  /// Whether the custom menu opened with picks already in it. Only then does
  /// an empty Done mean "take them down" rather than "I chose nothing".
  bool _hadPicks = false;

  void _openCustom(List<PlaybackChannel> current) => setState(() {
    _picks = <String>[for (final PlaybackChannel c in current) c.id];
    _hadPicks = current.isNotEmpty;
  });

  void _closeCustom() => setState(() => _picks = null);

  /// Applies and closes the whole sheet, not just the menu: the driver is
  /// done choosing, and the graphs are behind it.
  Future<void> _applyCustom(List<String> picks) async {
    final NavigatorState navigator = Navigator.of(context);
    await ref
        .read(playbackChannelsControllerProvider.notifier)
        .show(picks, widget.available);
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final MediaQueryData media = MediaQuery.of(context);
    final List<String>? picks = _picks;

    // Taller than the route allows, so the sheet is clamped to full height
    // under the status bar whatever the tab holds.
    return PopScope(
      // The system back button leaves the custom menu before the sheet.
      canPop: picks == null,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _closeCustom();
      },
      child: SizedBox(
        height: media.size.height,
        // Opaque, unlike the shorter sheets: at full height the blur turned the
        // replay's lanes behind it into a mottled texture under every row.
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.sheet),
            ),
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
                const SizedBox(height: AppSpacing.sm),
                _SheetTitle(
                  title: picks == null
                      ? strings.playbackDisplayTitle
                      : strings.playbackGraphsCustom,
                  onBack: picks == null ? null : _closeCustom,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (picks == null) ...<Widget>[
                  RlSegmented(
                    segments: <RlSegment>[
                      RlSegment(label: strings.playbackTabMap),
                      RlSegment(label: strings.playbackTabGraph),
                    ],
                    selectedIndex: _tab,
                    onSelected: (int index) => setState(() => _tab = index),
                  ),
                  const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
                ],
                Expanded(
                  child: picks != null
                      ? _CustomMenu(
                          available: widget.available,
                          picks: picks,
                          onChanged: (List<String> next) =>
                              setState(() => _picks = next),
                        )
                      : _tab == 0
                      ? _MapTab(
                          available: widget.available,
                          forLap: widget.forLap,
                        )
                      : _GraphTab(
                          available: widget.available,
                          onCustom: _openCustom,
                          zoom: widget.zoom,
                        ),
                ),
                const SizedBox(height: AppSpacing.md),
                RlButton(
                  label: strings.actionDone,
                  onPressed: picks == null
                      ? () => Navigator.of(context).pop()
                      : picks.isEmpty && !_hadPicks
                      ? null
                      : () => _applyCustom(picks),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The sheet's title, with a way back when it is showing a menu within it.
class _SheetTitle extends StatelessWidget {
  const _SheetTitle({required this.title, required this.onBack});

  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: RlIconButton.extent,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              title,
              style: context.typography.titleLarge?.copyWith(
                fontSize: 20,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: RlIconButton.plain(
                icon: RlGlyph(
                  RlGlyphs.chevronLeft,
                  color: context.palette.ink,
                  strokeWidth: 2.2,
                ),
                semanticLabel: context.strings.actionBack,
                onPressed: onBack,
              ),
            ),
        ],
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
    final String? mapChannel = ref.watch(playbackMapChannelProvider);
    final PlaybackChannelsController controller = ref.read(
      playbackChannelsControllerProvider.notifier,
    );

    // A drive leads with what it can colour by and ends on Off; a lap leads
    // with its own timing, which is what the map shows when nothing else does.
    final List<_MapOption> options = <_MapOption>[
      if (forLap) (id: null, label: strings.lapPlaybackMapNone),
      for (final PlaybackChannel channel in _overlayOrder(available))
        (id: channel.id, label: channel.label),
      if (!forLap) (id: null, label: strings.freeDriveMapNone),
    ];

    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        RlSwitchRow(
          label: strings.playbackMapToggle,
          value: ref.watch(playbackViewProvider).onMap,
          onChanged: (bool onMap) =>
              ref.read(playbackViewProvider.notifier).setOnMap(onMap: onMap),
        ),
        const SizedBox(height: AppSpacing.md),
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

/// One radio row: the channel it selects, null for the screen's default.
typedef _MapOption = ({String? id, String label});

/// One row per preset, and one that opens the full channel list.
///
/// One row is selected at a time, like the map tab beside it. Which channels
/// a preset plots is said on its own row and nowhere else.
class _GraphTab extends ConsumerWidget {
  const _GraphTab({
    required this.available,
    required this.onCustom,
    required this.zoom,
  });

  final GraphZoom? zoom;

  final List<PlaybackChannel> available;

  /// Opens the custom menu, given the custom graphs already up. Empty when a
  /// preset is: its channels are not the driver's picks.
  final ValueChanged<List<PlaybackChannel>> onCustom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final List<PlaybackChannel> shown = shownChannels(
      ref.watch(playbackChannelsControllerProvider),
      available,
    );
    final PlaybackChannelsController controller = ref.read(
      playbackChannelsControllerProvider.notifier,
    );
    final List<PlaybackPreset> presets = <PlaybackPreset>[
      for (final PlaybackPreset preset in PlaybackPreset.all)
        if (preset.resolve(available).isNotEmpty) preset,
    ];
    final List<PlaybackChannel> custom =
        presets.any((PlaybackPreset p) => controller.matches(p, available))
        ? const <PlaybackChannel>[]
        : shown;

    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        _Group(
          children: <Widget>[
            for (final PlaybackPreset preset in presets)
              _GraphOption(
                label: _presetLabel(strings, preset),
                detail: _names(preset.resolve(available)),
                selected: controller.matches(preset, available),
                onTap: () => controller.togglePreset(preset, available),
              ),
            _GraphOption(
              label: strings.playbackGraphsCustom,
              detail: custom.isEmpty
                  ? strings.playbackGraphsCustomHint(
                      PlaybackChannel.maxSelected,
                    )
                  : _names(custom),
              selected: custom.isNotEmpty,
              opensMenu: true,
              onTap: () => onCustom(custom),
            ),
          ],
        ),
        if (zoom case final GraphZoom zoom) _ZoomGroup(zoom: zoom),
      ],
    );
  }

  /// Channel names on one line, without the units an engine channel carries
  /// in its name: 'Coolant Temp (C)' is a column heading, not prose.
  static String _names(List<PlaybackChannel> channels) => <String>[
    for (final PlaybackChannel channel in channels)
      channel.label.replaceAll(RegExp(r'\s*\([^)]*\)'), ''),
  ].join(', ');

  static String _presetLabel(AppStrings strings, PlaybackPreset preset) {
    return switch (preset.id) {
      PlaybackPreset.handlingId => strings.lapPlaybackPresetHandling,
      PlaybackPreset.shiftingId => strings.lapPlaybackPresetShifting,
      PlaybackPreset.inputsId => strings.lapPlaybackPresetInputs,
      PlaybackPreset.powerId => strings.lapPlaybackPresetPower,
      PlaybackPreset.temperaturesId => strings.lapPlaybackPresetTemperatures,
      _ => strings.lapPlaybackPresetElevation,
    };
  }
}

/// How many seconds of the lap the graphs show. Nothing on a lap too short to
/// zoom.
class _ZoomGroup extends StatefulWidget {
  const _ZoomGroup({required this.zoom});

  final GraphZoom zoom;

  @override
  State<_ZoomGroup> createState() => _ZoomGroupState();
}

class _ZoomGroupState extends State<_ZoomGroup> {
  late double? _windowS = widget.zoom.windowS;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final List<double?> offered = playbackWindowsFor(widget.zoom.totalS);
    if (offered.length < 2) return const SizedBox.shrink();
    final int at = offered.indexOf(_windowS);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _GroupHeader(label: strings.playbackWindowLabel),
          RlSegmented(
            semanticLabel: strings.playbackWindowLabel,
            segments: <RlSegment>[
              for (final double? w in offered)
                RlSegment(
                  label: w == null
                      ? strings.playbackWindowAll
                      : strings.playbackWindow(w.toInt()),
                ),
            ],
            // A window longer than the lap already shows all of it.
            selectedIndex: at < 0 ? offered.length - 1 : at,
            onSelected: (int i) {
              setState(() => _windowS = offered[i]);
              widget.zoom.onChanged(offered[i]);
            },
          ),
        ],
      ),
    );
  }
}

class _GraphOption extends StatelessWidget {
  const _GraphOption({
    required this.label,
    required this.detail,
    required this.selected,
    required this.onTap,
    this.opensMenu = false,
  });

  final String label;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  /// Ends on a chevron and closes the list, so it carries no rule beneath.
  final bool opensMenu;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return _Rule(
      show: !opensMenu,
      child: MergeSemantics(
        child: Semantics(
          selected: selected,
          child: RlPressable(
            onPressed: onTap,
            scale: 0.99,
            highlightRadius: AppRadii.lg,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Row(
                children: <Widget>[
                  RlRadioMark(selected: selected),
                  const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(label, style: context.typography.bodyLarge),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          detail,
                          style: context.typography.bodySmall?.copyWith(
                            color: palette.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (opensMenu)
                    RlGlyph(
                      RlGlyphs.chevronRight,
                      size: 18,
                      color: palette.inkMuted,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every channel the recording has, to pick up to three from.
///
/// The number on a row is its place in the stack. That is also what explains
/// a fourth pick: the 3 moves from the old row to the new one.
class _CustomMenu extends ConsumerWidget {
  const _CustomMenu({
    required this.available,
    required this.picks,
    required this.onChanged,
  });

  final List<PlaybackChannel> available;
  final List<String> picks;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UnitSystem units = ref.watch(unitsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _PickCount(
          count: picks.length,
          onClear: picks.isEmpty ? null : () => onChanged(const <String>[]),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: <Widget>[
              _Group(
                children: <Widget>[
                  for (int i = 0; i < available.length; i++)
                    _ChannelRow(
                      channel: available[i],
                      units: units,
                      place: picks.contains(available[i].id)
                          ? picks.indexOf(available[i].id) + 1
                          : null,
                      isLast: i == available.length - 1,
                      onTap: () =>
                          onChanged(toggledGraphs(picks, available[i].id)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A channel's colour on lap playback and drive replay, wherever it appears:
/// lane line and readout. Fixed per channel rather than per slot, so a graph
/// keeps its colour when the stack is reordered.
Color playbackChannelColor(AppPalette palette, String channelId) {
  return switch (channelId) {
    PlaybackChannel.speedId => palette.ink,
    PlaybackChannel.longitudinalGId => palette.channelSeries[2],
    PlaybackChannel.lateralGId => palette.channelSeries[0],
    PlaybackChannel.altitudeId => palette.inkMuted,
    // Not the grey at 4: the elevation preset stacks this under altitude.
    PlaybackChannel.verticalGId => palette.channelSeries[5],
    _ => palette.channelSeries[_engineHue(channelId)],
  };
}

/// Engine channels share the hues the built-ins leave. The known ones are
/// dealt out so no two in a preset match; the rest are picked by name, so a
/// channel keeps its colour from one drive to the next.
int _engineHue(String channelId) =>
    switch (PlaybackSignal.ofEngineChannel(channelId)) {
      PlaybackSignal.rpm ||
      PlaybackSignal.brake ||
      PlaybackSignal.coolantTemp => _engineHues[0],
      PlaybackSignal.throttle || PlaybackSignal.oilTemp => _engineHues[1],
      PlaybackSignal.gear ||
      PlaybackSignal.steering ||
      PlaybackSignal.boost ||
      PlaybackSignal.engineLoad ||
      PlaybackSignal.intakeTemp => _engineHues[2],
      _ => _engineHues[_nameHash(channelId) % _engineHues.length],
    };

const List<int> _engineHues = <int>[1, 3, 5];

int _nameHash(String name) =>
    name.codeUnits.fold(0, (int sum, int unit) => sum + unit);

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xs,
        0,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: context.typography.labelMedium?.copyWith(
            fontSize: 13,
            letterSpacing: 0.4,
            color: context.palette.inkMuted,
          ),
        ),
      ),
    );
  }
}

/// How many of the three are picked, and the way to start over.
class _PickCount extends StatelessWidget {
  const _PickCount({required this.count, required this.onClear});

  final int count;

  /// Null when nothing is picked. Clear stays in place, dimmed, so the row
  /// does not shift as the last pick goes.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return Row(
      children: <Widget>[
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            strings.freeDriveChannelCount(count, PlaybackChannel.maxSelected),
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkMuted,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
        RlPressable(
          onPressed: onClear,
          highlightRadius: AppRadii.sm,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
            ),
            child: Text(
              strings.playbackGraphsClear,
              style: context.typography.labelLarge?.copyWith(
                color: palette.accent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One group of rows. Plain on the sheet: the Map and Graph switch is the
/// only glass here, so it reads as the control that changes the page.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.channel,
    required this.units,
    required this.place,
    required this.isLast,
    required this.onTap,
  });

  final PlaybackChannel channel;
  final UnitSystem units;

  /// Its place in the stack, counting from 1 at the top; null when off.
  final int? place;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String unit = channel.unitFor(units);
    return _Rule(
      show: !isLast,
      child: MergeSemantics(
        child: Semantics(
          checked: place != null,
          child: RlPressable(
            onPressed: onTap,
            scale: 0.99,
            highlightRadius: AppRadii.lg,
            child: SizedBox(
              height: 52,
              child: Row(
                children: <Widget>[
                  _PlaceMark(place: place),
                  const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
                  Expanded(
                    child: Text(
                      channel.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.typography.bodyLarge,
                    ),
                  ),
                  if (unit.isNotEmpty)
                    Text(
                      unit,
                      style: context.typography.bodySmall?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The check mark, carrying the pick's place in the stack.
class _PlaceMark extends StatelessWidget {
  const _PlaceMark({required this.place});

  final int? place;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int? place = this.place;
    return AnimatedContainer(
      duration: AppDurations.instant,
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: place == null ? 0 : 1),
        shape: BoxShape.circle,
        border: Border.all(
          color: place == null ? palette.hairline : palette.accent,
          width: 2,
        ),
      ),
      child: place == null
          ? null
          : Text(
              '$place',
              textScaler: TextScaler.noScaling,
              style: AppTypography.numeric(size: 12, color: palette.onAccent),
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
