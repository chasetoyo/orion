import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/database/track_store.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../lap_timer/application/selected_track_controller.dart';
import '../../settings/application/units_controller.dart';
import '../../shell/shell_tab.dart';
import '../application/track_removal_controller.dart';
import '../application/track_sessions.dart';
import '../application/track_wizard_controller.dart';
import '../application/tracks_providers.dart';
import 'track_layout_edit_screen.dart';
import 'track_map_screen.dart';
import 'track_wizard_screen.dart';
import 'widgets/layout_picker.dart';
import 'widgets/track_layout_mark.dart';
import 'widgets/track_sessions_section.dart';

/// A track: its outline, which layout is showing, the numbers that describe
/// it, and the sessions driven on it.
///
/// A driver's own layout carries "Edit" until a session is timed on it, then
/// "Locked": its lines are what those laps were measured against, so the way
/// to change it is to copy it. The server enforces the same rule.
class TrackDetailScreen extends ConsumerWidget {
  const TrackDetailScreen({
    required this.trackId,
    this.fromTimer = false,
    super.key,
  });

  static Route<void> route(String trackId, {bool fromTimer = false}) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'track_detail'),
      builder: (_) => TrackDetailScreen(trackId: trackId, fromTimer: fromTimer),
    );
  }

  final String trackId;

  /// Whether the timer opened it to change which layout it times, so picking
  /// one here is all it takes.
  final bool fromTimer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<StoredTrack?> track = ref.watch(
      trackByIdProvider(trackId),
    );
    final StoredTrack? value = track.valueOrNull;

    return switch (track) {
      // Only before the first answer. A sync reloads this, and blanking the page
      // for it would forget which layout was showing.
      AsyncLoading<StoredTrack?>() when value == null => const RlScaffold(
        body: SizedBox.shrink(),
      ),
      _ when value == null => RlScaffold(
        appBar: const RlAppBar(title: '', showTitle: false),
        body: track.hasError
            ? RlFailureState(
                error: track.error,
                onRetry: () async => ref.invalidate(trackByIdProvider(trackId)),
              )
            : RlEmptyState(
                glyph: RlGlyphs.track,
                title: strings.errorNotFound,
                message: strings.tracksEmptyBody,
              ),
      ),
      _ => _TrackDetail(track: value, fromTimer: fromTimer),
    };
  }

  static String eyebrowOf(StoredTrack track, AppStrings strings) {
    return <String>[if (track.country != null) track.country!].join(' · ');
  }
}

/// Whether [config] has sessions on it, as the server last said or as this
/// device already knows from its own synced sessions.
bool _isLocked(StoredTrackConfig config, List<StoredSession> sessions) =>
    config.hasSessions ||
    sessions.any((StoredSession s) => s.trackConfigId == config.id);

class _TrackDetail extends ConsumerStatefulWidget {
  const _TrackDetail({required this.track, required this.fromTimer});

  final StoredTrack track;
  final bool fromTimer;

  @override
  ConsumerState<_TrackDetail> createState() => _TrackDetailState();
}

class _TrackDetailState extends ConsumerState<_TrackDetail> {
  /// Room the map leaves for the layout, the stats, the first session and the
  /// top of the second: a list that ends flush with the bar looks finished.
  static const double _belowMap = 344;

  /// Which layout is showing. Starts on the one the timer has selected, if it
  /// is on this track, else the track's default.
  String? _configId;

  StoredTrackConfig? _viewed(StoredTrack track) {
    final String? selected =
        _configId ?? ref.read(selectedTrackConfigIdProvider);
    return track.configs
            .where((StoredTrackConfig c) => c.id == selected)
            .firstOrNull ??
        track.defaultConfig;
  }

  /// Opened from the timer, the layout on screen is the one it times.
  Future<void> _show(String configId) async {
    setState(() => _configId = configId);
    if (!widget.fromTimer) return;
    await ref.read(selectedTrackConfigIdProvider.notifier).select(configId);
  }

  /// Runs [author], then shows the layout it added, if it added one.
  Future<void> _showAdded(Future<void> Function() author) async {
    final TrackStore store = ref.read(trackStoreProvider);
    final String trackId = widget.track.id;
    final Set<String> before = <String>{
      for (final StoredTrackConfig c in widget.track.configs) c.id,
    };
    await author();
    final StoredTrack? after = await store.trackById(trackId);
    final StoredTrackConfig? added = after?.configs
        .where((StoredTrackConfig c) => c.isMine && !before.contains(c.id))
        .firstOrNull;
    if (added != null && mounted) await _show(added.id);
  }

  Future<void> _pickLayout(StoredTrack track) async {
    final String? picked = await showLayoutPicker(
      context,
      title: context.strings.trackLayoutPickerTitle,
      layouts: track.configs,
      currentId: _viewed(track)?.id,
    );
    if (picked != null && mounted) await _show(picked);
  }

  Future<void> _showLocked(StoredTrackConfig config) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final bool? copy = await showRlSheet<bool>(
      context: context,
      builder: (BuildContext sheet) => RlSheet(
        title: strings.trackLockedTitle,
        message: strings.trackLockedBody(config.name),
        children: <Widget>[
          RlButton(
            label: strings.trackLockedCopy,
            onPressed: () => Navigator.of(sheet).pop(true),
          ),
          const SizedBox(height: AppSpacing.sm),
          RlButton(
            label: strings.trackLockedNotNow,
            variant: RlButtonVariant.quiet,
            onPressed: () => Navigator.of(sheet).pop(),
          ),
        ],
      ),
    );
    if (copy != true) return;
    await _showAdded(
      () => navigator.push(
        TrackLayoutEditScreen.route(
          CopyLayoutWizard(config.trackId, config.id),
        ),
      ),
    );
  }

  void _edit(StoredTrackConfig config) => Navigator.of(context).push(
    TrackLayoutEditScreen.route(EditLayoutWizard(config.trackId, config.id)),
  );

  void _openMap(StoredTrack track, StoredTrackConfig config) {
    Navigator.of(context).push(
      TrackMapScreen.route(
        trackId: track.id,
        config: config,
        trackName: track.name,
        centre: track.center,
      ),
    );
  }

  Future<void> _startTiming(StoredTrackConfig config) async {
    final NavigatorState navigator = Navigator.of(context);
    await ref.read(selectedTrackConfigIdProvider.notifier).select(config.id);
    ref.read(shellTabProvider.notifier).select(ShellTab.lapTimer);
    navigator.popUntil((Route<dynamic> route) => route.isFirst);
  }

  Future<void> _menu(
    StoredTrack track,
    StoredTrackConfig? config,
    bool locked,
  ) async {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final _MenuChoice? choice = await showRlSheet<_MenuChoice>(
      context: context,
      builder: (BuildContext sheet) => RlSheet(
        title: track.name,
        children: <Widget>[
          RlSheetMenu(
            children: <Widget>[
              if (config != null && config.isMine && !locked)
                RlListRow(
                  label: strings.trackMenuEditLayout,
                  glyph: RlGlyphs.pencil,
                  showChevron: false,
                  onTap: () => Navigator.of(sheet).pop(_MenuChoice.editLayout),
                ),
              RlListRow(
                label: strings.trackMenuAddLayout,
                glyph: RlGlyphs.plus,
                showChevron: false,
                onTap: () => Navigator.of(sheet).pop(_MenuChoice.addLayout),
              ),
              if (track.isMine)
                RlListRow(
                  label: strings.trackMenuEditTrack,
                  glyph: RlGlyphs.sliders,
                  showChevron: false,
                  onTap: () => Navigator.of(sheet).pop(_MenuChoice.editTrack),
                ),
              if (track.isMine)
                RlListRow(
                  label: strings.trackMenuDeleteTrack,
                  glyph: RlGlyphs.trash,
                  tone: palette.destructive,
                  showChevron: false,
                  onTap: () => Navigator.of(sheet).pop(_MenuChoice.delete),
                ),
            ],
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case _MenuChoice.editLayout:
        _edit(config!);
      case _MenuChoice.addLayout:
        final NavigatorState navigator = Navigator.of(context);
        await _showAdded(
          () => navigator.push(
            TrackWizardScreen.route(NewLayoutWizard(track.id)),
          ),
        );
      case _MenuChoice.editTrack:
        await Navigator.of(context).push(
          TrackWizardStepScreen.route(
            EditTrackWizard(track.id),
            TrackWizardStep.basics,
          ),
        );
      case _MenuChoice.delete:
        await _deleteTrack(track);
    }
  }

  Future<void> _deleteTrack(StoredTrack track) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.trackDeleteTrackTitle,
      message: ref.read(sessionsForTrackProvider(track.id)).isEmpty
          ? strings.trackDeleteTrackBody
          : strings.trackDeleteTrackKeepsSessions,
      confirmLabel: strings.trackDeleteTrackConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;
    final bool removed = await ref
        .read(trackRemovalControllerProvider.notifier)
        .removeTrack(track.id);
    if (removed) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final StoredTrack track = widget.track;
    final StoredTrackConfig? config = _viewed(track);
    final List<StoredSession> sessions = ref.watch(
      sessionsForTrackProvider(track.id),
    );
    final bool locked = config != null && _isLocked(config, sessions);
    final AppFailure? removal = ref.watch(trackRemovalControllerProvider);

    return RlScaffold(
      appBar: RlAppBar(
        title: track.name,
        eyebrow: track.isMine
            ? strings.trackCreatedByYou
            : TrackDetailScreen.eyebrowOf(track, strings),
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: RlGlyph(RlGlyphs.more, color: palette.ink),
            semanticLabel: strings.trackMenuSemantics,
            onPressed: () => _menu(track, config, locked),
          ),
        ],
      ),
      // A Column and not bottomBar: the scaffold lets its body run under the
      // bar, which would hide the last rows behind it.
      body: Column(
        children: <Widget>[
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) => ShaderMask(
                // Rows dissolve into the bar, so a cut-off one reads as more to
                // scroll to. The list's bottom padding clears the fade at rest.
                blendMode: BlendMode.dstIn,
                shaderCallback: (Rect bounds) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: const <Color>[Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                  stops: <double>[1 - AppSpacing.xxxl / bounds.height, 1],
                ).createShader(bounds),
                child: ListView(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
                  children: <Widget>[
                    RlPressable(
                      onPressed: config == null
                          ? null
                          : () => _openMap(track, config),
                      scale: 0.99,
                      semanticLabel: config == null
                          ? track.name
                          : strings.trackMapOpenSemantics(config.name),
                      // Full width and tall, so two layouts of one track read as
                      // different shapes when the driver flips between them, but
                      // short enough that the sessions start above the fold.
                      child: TrackLayoutMark(
                        config: config,
                        size: box.maxWidth,
                        height: math
                            .min(box.maxWidth * 0.95, box.maxHeight - _belowMap)
                            .clamp(160.0, 420.0),
                        strokeWidth: 3,
                        padding: AppSpacing.xl,
                        color: palette.accent,
                        dot: palette.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (removal != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.page,
                          0,
                          AppSpacing.page,
                          AppSpacing.md,
                        ),
                        child: RlNotice(message: removal.describe(strings)),
                      ),
                    if (config == null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.page,
                        ),
                        child: RlEmptyState(
                          glyph: RlGlyphs.track,
                          title: strings.trackConfigsEmptyTitle,
                          message: strings.trackConfigsEmptyBody,
                        ),
                      )
                    else ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.page,
                        ),
                        child: _LayoutCard(
                          config: config,
                          layoutCount: track.configs.length,
                          locked: locked,
                          onPick: track.configs.length > 1
                              ? () => _pickLayout(track)
                              : null,
                          onEdit: () => _edit(config),
                          onLocked: () => _showLocked(config),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.page,
                        ),
                        child: _Stats(config: config, units: units),
                      ),
                      TrackSessionsSection(trackId: track.id),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (config != null)
            _UseTrackBar(
              configId: config.id,
              onPressed: () => _startTiming(config),
            ),
        ],
      ),
    );
  }
}

class _UseTrackBar extends ConsumerWidget {
  const _UseTrackBar({required this.configId, required this.onPressed});

  final String configId;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final bool isSelected =
        ref.watch(selectedTrackConfigIdProvider) == configId;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: isSelected
              ? RlButton(
                  label: context.strings.trackMapDeselect,
                  variant: RlButtonVariant.secondary,
                  onPressed: () =>
                      ref.read(selectedTrackConfigIdProvider.notifier).clear(),
                )
              : RlButton(
                  label: context.strings.trackMapSelect,
                  onPressed: onPressed,
                ),
        ),
      ),
    );
  }
}

enum _MenuChoice { editLayout, addLayout, editTrack, delete }

/// Which layout is showing, and what can be done to it.
class _LayoutCard extends StatelessWidget {
  const _LayoutCard({
    required this.config,
    required this.layoutCount,
    required this.locked,
    required this.onPick,
    required this.onEdit,
    required this.onLocked,
  });

  final StoredTrackConfig config;
  final int layoutCount;
  final bool locked;
  final VoidCallback? onPick;
  final VoidCallback onEdit;
  final VoidCallback onLocked;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final Widget trailing;
    if (config.isMine && !locked) {
      trailing = RlPressable(
        onPressed: onEdit,
        semanticLabel: strings.trackMenuEditLayout,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Text(
            strings.trackLayoutEdit,
            style: context.typography.titleMedium?.copyWith(
              color: palette.accent,
            ),
          ),
        ),
      );
    } else if (config.isMine) {
      trailing = RlPressable(
        onPressed: onLocked,
        semanticLabel: strings.trackLockedTitle,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              RlGlyph(RlGlyphs.lock, size: 15, color: palette.inkMuted),
              const SizedBox(width: AppSpacing.xs),
              Text(
                strings.trackLayoutLocked,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ],
          ),
        ),
      );
    } else if (onPick != null) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            strings.trackLayoutCount(layoutCount),
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          RlGlyph(RlGlyphs.chevronDown, size: 16, color: palette.inkMuted),
        ],
      );
    } else {
      trailing = const SizedBox.shrink();
    }

    // No horizontal padding: the page already insets it, so the text lines up
    // with the title above.
    final Widget card = Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.trackLayoutLabel,
                  style: context.typography.bodySmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        config.name,
                        style: context.typography.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (config.isMine && onPick != null) ...<Widget>[
                      const SizedBox(width: AppSpacing.xs),
                      RlGlyph(
                        RlGlyphs.chevronDown,
                        size: 14,
                        color: palette.inkMuted,
                      ),
                    ],
                  ],
                ),
                // A layout with no recorded line has nothing to time against.
                if (config.startLine == null)
                  Text(
                    strings.lapTimerNoStartLineTitle,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
    // Not wrapped when there is nothing to pick: a disabled pressable dims its
    // child, and the Edit inside it is very much live.
    final VoidCallback? pick = onPick;
    if (pick == null) return card;
    return RlPressable(
      onPressed: pick,
      scale: 0.99,
      semanticLabel: config.name,
      child: card,
    );
  }
}

/// Length, sectors (or corners) and direction, side by side.
class _Stats extends StatelessWidget {
  const _Stats({required this.config, required this.units});

  final StoredTrackConfig config;
  final UnitSystem units;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final Distance? length = config.length;
    final int splits = TrackGeometry.parseSegments(config.splitLines).length;
    final int corners = TrackGeometry.parsePoints(config.corners).length;
    final TrackDirection? direction = config.direction;

    final List<({RlGlyphs glyph, String value, String label})> cells =
        <({RlGlyphs glyph, String value, String label})>[
          (
            glyph: RlGlyphs.ruler,
            value: length == null ? '—' : length.lengthLabel(units, strings),
            label: strings.trackStatLength,
          ),
          if (splits > 0 || corners == 0)
            (
              glyph: RlGlyphs.corner,
              value: splits > 0 ? '${splits + 1}' : '—',
              label: strings.trackStatSectors,
            )
          else
            (
              glyph: RlGlyphs.corner,
              value: '$corners',
              label: strings.trackStatCorners,
            ),
          (
            glyph: RlGlyphs.clockwise,
            // The server derives it, from corners or a user-made outline. Never
            // work it out here: a curated line's points do not follow the lap.
            value: switch (direction) {
              TrackDirection.clockwise => strings.wizardClockwise,
              TrackDirection.anticlockwise => strings.wizardAnticlockwise,
              null => '—',
            },
            label: strings.trackStatDirection,
          ),
        ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: IntrinsicHeight(
        child: Row(
          children: <Widget>[
            for (int i = 0; i < cells.length; i++) ...<Widget>[
              if (i > 0)
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: palette.hairline,
                ),
              Expanded(
                child: Padding(
                  // The first cell starts on the page edge, like the title, and
                  // each later one clears its divider.
                  padding: EdgeInsets.only(left: i == 0 ? 0 : AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      RlGlyph(cells[i].glyph, size: 18, color: palette.accent),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        cells[i].value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.typography.titleMedium,
                      ),
                      Text(
                        cells[i].label,
                        style: context.typography.bodySmall?.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
