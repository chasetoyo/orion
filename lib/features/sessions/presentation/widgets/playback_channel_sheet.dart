import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_radio_mark.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/playback_channel.dart';
import '../../application/playback_channels_controller.dart';

/// The Display sheet: what colours the map. The graphs are picked beside them.
///
/// A lap [hasPace] to colour by; a drive with no line to time it at has not.
Future<void> showPlaybackChannelSheet({
  required BuildContext context,
  required List<PlaybackChannel> available,
  bool hasPace = true,
}) {
  return showRlSheet<void>(
    context: context,
    builder: (_) =>
        PlaybackDisplaySheet(available: available, hasPace: hasPace),
  );
}

/// Puts the driver's own graphs up, and opens the list to change them. [shown]
/// stands in until they have picked some.
Future<void> pickPlaybackGraphs({
  required BuildContext context,
  required PlaybackChannelsController controller,
  required List<PlaybackChannel> shown,
  required List<PlaybackChannel> offered,
}) async {
  final List<String> own = <String>[
    for (final String id in controller.custom)
      if (offered.any((PlaybackChannel c) => c.id == id)) id,
  ];
  final List<String> picks = own.isEmpty
      ? <String>[for (final PlaybackChannel c in shown) c.id]
      : own;
  await controller.show(picks, offered);
  if (!context.mounted) return;
  await showPlaybackGraphSheet(
    context: context,
    available: offered,
    picks: picks,
    onChanged: (List<String> next) => controller.showCustom(next, offered),
  );
}

/// The driver's own graphs. They change behind the sheet as they
/// are picked.
Future<void> showPlaybackGraphSheet({
  required BuildContext context,
  required List<PlaybackChannel> available,
  required List<String> picks,
  required ValueChanged<List<String>> onChanged,
}) {
  List<String> current = picks;
  return showRlSheet<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setState) => RlSheet(
        title: context.strings.playbackViewGraphs,
        actions: <Widget>[
          RlButton(
            label: context.strings.actionDone,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
        children: <Widget>[
          _ChannelRows(
            available: available,
            picks: current,
            onChanged: (List<String> next) {
              setState(() => current = next);
              onChanged(next);
            },
          ),
        ],
      ),
    ),
  );
}

class PlaybackDisplaySheet extends StatelessWidget {
  const PlaybackDisplaySheet({
    required this.available,
    required this.hasPace,
    super.key,
  });

  final List<PlaybackChannel> available;
  final bool hasPace;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final MediaQueryData media = MediaQuery.of(context);

    // Taller than the route allows, so the sheet is clamped to full height
    // under the status bar however many channels there are.
    return SizedBox(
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
              SizedBox(
                height: RlIconButton.extent,
                child: Center(
                  child: Semantics(
                    header: true,
                    child: Text(
                      strings.playbackDisplayTitle,
                      style: context.typography.titleLarge?.copyWith(
                        fontSize: 20,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: _MapColours(available: available, hasPace: hasPace),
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

class _MapColours extends ConsumerWidget {
  const _MapColours({required this.available, required this.hasPace});

  final List<PlaybackChannel> available;
  final bool hasPace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final String? stored = ref.watch(playbackMapChannelProvider);
    // Chosen on a lap, it leaves a drive on the default.
    final String? mapChannel = !hasPace && stored == playbackMapPace
        ? null
        : stored;
    final PlaybackChannelsController controller = ref.read(
      playbackChannelsControllerProvider.notifier,
    );

    // Where it braked leads: that is what the map shows when nothing else does.
    final List<_MapOption> options = <_MapOption>[
      (id: null, label: strings.playbackMapPhases),
      if (hasPace) (id: playbackMapPace, label: strings.lapPlaybackMapNone),
      for (final PlaybackChannel channel in _overlayOrder(available))
        (id: channel.id, label: channel.name),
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

class _ChannelRows extends ConsumerWidget {
  const _ChannelRows({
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
    final bool full = picks.length >= PlaybackChannel.maxSelected;
    return _Group(
      children: <Widget>[
        for (int i = 0; i < available.length; i++)
          _ChannelRow(
            channel: available[i],
            units: units,
            picked: picks.contains(available[i].id),
            isLast: i == available.length - 1,
            onTap: full && !picks.contains(available[i].id)
                ? null
                : () => onChanged(toggledGraphs(picks, available[i].id)),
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
      PlaybackSignal.enginePower ||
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

/// One group of rows, plain on the sheet.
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
    required this.picked,
    required this.isLast,
    required this.onTap,
  });

  final PlaybackChannel channel;
  final UnitSystem units;

  final bool picked;
  final bool isLast;

  /// Null when there is no room for another.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String unit = channel.unitFor(units);
    return _Rule(
      show: !isLast,
      child: MergeSemantics(
        child: Semantics(
          checked: picked,
          enabled: onTap != null,
          child: RlPressable(
            onPressed: onTap,
            scale: 0.99,
            highlightRadius: AppRadii.lg,
            child: SizedBox(
              height: 52,
              child: Row(
                children: <Widget>[
                  _PickMark(picked: picked, enabled: onTap != null),
                  const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
                  Expanded(
                    child: Text(
                      channel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.typography.bodyLarge?.copyWith(
                        color: onTap == null ? context.palette.inkFaint : null,
                      ),
                    ),
                  ),
                  if (unit.isNotEmpty)
                    Text(
                      unit,
                      style: context.typography.bodySmall?.copyWith(
                        color: onTap == null
                            ? context.palette.inkFaint
                            : context.palette.inkMuted,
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

class _PickMark extends StatelessWidget {
  const _PickMark({required this.picked, required this.enabled});

  final bool picked;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return AnimatedContainer(
      duration: AppDurations.instant,
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: picked ? 1 : 0),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
        border: Border.all(
          color: picked
              ? palette.accent
              : enabled
              ? palette.inkFaint
              : palette.hairline,
          width: 2,
        ),
      ),
      child: picked
          ? RlGlyph(
              RlGlyphs.check,
              size: 16,
              color: palette.onAccent,
              strokeWidth: 2.4,
            )
          : null,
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
