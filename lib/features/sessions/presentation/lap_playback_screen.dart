import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_map.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_scrubber.dart';
import '../../../widgets/rl_segmented.dart';
import '../../settings/application/units_controller.dart';
import '../application/drive_line.dart';
import '../application/drive_trace.dart';
import '../application/driving_line.dart';
import '../application/ghost_lap.dart';
import '../application/lap_analysis.dart';
import '../application/lap_shape.dart';
import '../application/lap_trace.dart';
import '../application/lap_trace_providers.dart';
import '../application/lap_turns.dart';
import '../application/playback_channel.dart';
import '../application/playback_channels_controller.dart';
import '../application/playback_lap.dart';
import '../application/playback_view_controller.dart';
import '../application/retry_saved_session.dart';
import '../application/session_delta_controller.dart';
import '../application/session_insights_providers.dart';
import '../application/sessions_providers.dart';
import 'widgets/compare_pill.dart';
import 'widgets/comparison_splits.dart';
import 'widgets/ghost_lap_painter.dart';
import 'widgets/lane_guide.dart';
import 'widgets/lap_line_painter.dart';
import 'widgets/lap_picker_sheet.dart';
import 'widgets/lap_shape_view.dart';
import 'widgets/playback_channel_sheet.dart';
import 'widgets/playback_controls.dart';
import 'widgets/playback_drive_view.dart';
import 'widgets/playback_graphs_view.dart';
import 'widgets/playback_header.dart';
import 'widgets/playback_lanes.dart';
import 'widgets/playback_line_view.dart';
import 'widgets/turn_panel.dart';

/// A single lap's racing line, played back over its own recorded position, and
/// the one place two laps are compared.
///
/// Three views of the same moment, over one set of controls: the drive from
/// behind the car, the line on the track turn by turn, and the graphs. The header swaps the lap in place,
/// keeping the comparison, so one lap can be held against each of the others.
///
/// Auto-plays on entry, rolls from each lap into the next, and stops at the end
/// of the last one. It never loops, which matters for tests: a free-running
/// animation would make `pumpAndSettle()` hang forever.
class LapPlaybackScreen extends ConsumerStatefulWidget {
  const LapPlaybackScreen({
    required this.sessionId,
    required this.lapNumber,
    this.compareWith,
    this.turn,
    super.key,
  });

  static Route<void> route({
    required String sessionId,
    required int lapNumber,
    LapKey? compareWith,
    int? turn,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) => LapPlaybackScreen(
        sessionId: sessionId,
        lapNumber: lapNumber,
        compareWith: compareWith,
        turn: turn,
      ),
    );
  }

  final String sessionId;

  /// The lap it opens on.
  final int lapNumber;

  /// The lap it opens compared with. Null opens on [lapNumber] alone.
  final LapKey? compareWith;

  /// The turn it opens at: paused just before it, on the Line tab. Null plays
  /// from the start line on the tab last used.
  final int? turn;

  @override
  ConsumerState<LapPlaybackScreen> createState() => _LapPlaybackScreenState();
}

/// How far before a turn's slowest point a jump to it lands.
const double _turnLeadM = 45;

/// How much of the lap the Graphs tab shows zoomed in: a turn, the way into it
/// and the way out, on a long track or a short one.
const double _closeShare = 1 / 6;
const double _leastCloseS = 8;
const double _mostCloseS = 20;
const double _leastCloseM = 120;
const double _mostCloseM = 350;

/// The seconds across the graphs of a [totalS] long lap at [zoom]. By ratio,
/// so that the zoom runs at an even pace.
///
/// [firstS] is the lap the replay opened on, whose close-up the rest share.
double _windowS(double totalS, double firstS, double zoom) {
  final double close = (firstS * _closeShare).clamp(_leastCloseS, _mostCloseS);
  return totalS * math.pow(math.min(1, close / totalS), zoom);
}

/// Close enough to tell two lines through one corner apart.
const double _lineZoom = 18.3;

class _LapPlaybackScreenState extends ConsumerState<LapPlaybackScreen>
    with TickerProviderStateMixin {
  late int _lapNumber = widget.lapNumber;
  AnimationController? _controller;

  /// The lap playing. The last one played stays up until the next is in.
  PlaybackLap? _lap;

  /// The laps worked out: the one playing and those either side of it.
  final Map<int, PlaybackLap> _ready = <int, PlaybackLap>{};
  SessionScales? _scales;

  /// The first lap played, which the Graphs tab is laid out for: two laps a
  /// few metres or tenths apart must not change its scale as one ends.
  PlaybackLap? _first;

  /// The laps either side of this one against the compared lap.
  final Map<int, LapComparison> _besideComparisons = <int, LapComparison>{};

  /// What every lap's road is laid out from.
  GeoPoint? _origin;

  List<double> get _relativeElapsedS => _lap?.elapsedS ?? const <double>[];
  List<double> get _metres => _lap?.metres ?? const <double>[];
  Map<String, List<double?>> get _values =>
      _lap?.values ?? const <String, List<double?>>{};
  List<PlaybackChannel> get _available =>
      _lap?.available ?? const <PlaybackChannel>[];
  double _gapS = driveGapS;
  List<GeoPoint> get _positions => _lap?.positions ?? const <GeoPoint>[];
  Duration get _lapTime => _lap?.duration ?? Duration.zero;
  LapShape? get _shape => _lap?.shape;
  List<DrivePhase>? get _phases => _lap?.phases;

  /// How long the replay runs: the lap, or on the last one the ghost when it
  /// takes longer.
  Duration _realTime = Duration.zero;
  double _speed = playbackSpeeds.first;

  /// How far the Graphs tab is zoomed in on the car, from the whole lap at 0.
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  /// Set while the car glides to a turn: whether the replay runs on from it.
  bool? _afterGlide;

  /// Whether the replay is running, or will be once the car has glided over.
  bool get _playing => _afterGlide ?? _controller?.isAnimating ?? false;

  /// The compared lap, made ready to be driven along.
  (GhostLap, DriveLap?)? _ghostDrive;

  /// The colours of [_shape] last worked out, and what they were worked out
  /// from. They do not change with the playhead.
  final Map<int, (Object, List<LapInk>)> _inks =
      <int, (Object, List<LapInk>)>{};

  /// The replay's last frame while it runs: when it was, and how far through.
  (Duration, double)? _lastTick;

  /// How far past the end of the lap the frame that finished it was.
  double _overrunS = 0;

  /// How far into the lap being shown it starts.
  double _startsAtS = 0;

  /// Counts the jumps to another turn or lap, so the map glides to each instead of
  /// cutting.
  int _jumps = 0;

  /// The lap chosen to compare with. Lasts until this screen closes.
  late LapKey? _against = widget.compareWith;

  /// [_against], except while it is the lap playing: a lap against itself says
  /// nothing. The comparison is back on the lap after.
  LapKey? get _ghost => _against == _key ? null : _against;

  /// The comparison last worked out. Placing every sample of one lap on the
  /// other is too much to repeat on each frame.
  LapComparison? _comparison;

  /// The driver dragged the map off the car. Lasts for this replay only: a
  /// look around is not a change of the saved preference.
  bool _letGo = false;

  /// Whether the lap being shown plays as soon as its samples are in.
  late bool _autoPlay = widget.turn == null;

  /// The turn still to be gone to, once the lap and its turns are in.
  late int? _opensAt = widget.turn;

  /// Stands in for the tab last used, which opening at a turn leaves alone.
  late PlaybackTab? _tab = widget.turn == null ? null : PlaybackTab.line;

  /// The first lap's, kept for the rest: every lap covers the same ground, and
  /// re-framing the map a few metres differently for each one makes it jump.
  GeoBounds? _bounds;

  @override
  void initState() {
    super.initState();
    if (widget.compareWith case final LapKey key) unawaited(_loadGhost(key));
  }

  @override
  void dispose() {
    _controller?.dispose();
    _zoom.dispose();
    super.dispose();
  }

  LapKey get _key => (sessionId: widget.sessionId, lapNumber: _lapNumber);

  LapKey _keyOf(PlaybackLap lap) =>
      (sessionId: widget.sessionId, lapNumber: lap.lapNumber);

  /// Swaps the lap in place, from its start. A running replay runs on, and a
  /// paused one stays paused, unless [play] says which. With [rolledS] the car
  /// drove there, and is already that far in.
  void _showLap(int lapNumber, {bool? play, double? rolledS}) {
    final AnimationController? old = _controller;
    setState(() {
      // No controller yet: the lap before this one was still loading.
      _autoPlay = play ?? (old == null ? _autoPlay : _playing);
      _afterGlide = null;
      _lapNumber = lapNumber;
      _controller = null;
      _comparison = null;
      _opensAt = null;
      _startsAtS = rolledS ?? 0;
      if (rolledS == null) _jumps++;
    });
    // It may have been let go of while it was the lap playing.
    if (_ghost case final LapKey key) unawaited(_loadGhost(key));
    // Once the rebuild has let go of it.
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  /// The lap [step] places along from this one, or null at either end.
  int? _lapBeside(int step) {
    final List<int> laps = ref.read(playableLapsProvider(widget.sessionId));
    return step < 0
        ? laps.where((int n) => n < _lapNumber).lastOrNull
        : laps.where((int n) => n > _lapNumber).firstOrNull;
  }

  /// Runs the replay from where it stands, and on into the next lap.
  void _play() {
    final AnimationController? controller = _controller;
    if (controller == null) return;
    _afterGlide = null;
    // Pausing, scrubbing and changing speed all cancel this, so it is only
    // reached by playing to the end.
    _lastTick = null;
    _overrunS = 0;
    controller.forward().then((_) {
      if (!mounted || controller != _controller) return;
      final int? next = _lapBeside(1);
      if (next == null) return;
      _prepareNext();
      final bool rolls = _lap?.rollsInto(_ready[next]) ?? false;
      _showLap(next, play: true, rolledS: rolls ? _overrunS : null);
    });
  }

  void _onTick() {
    final AnimationController? controller = _controller;
    if (controller == null) return;
    if (controller.value >= _prepareFrom && _nextReady == null) {
      if (_prepareNext()) setState(() {});
    }
    final SchedulerBinding scheduler = SchedulerBinding.instance;
    // Set by hand rather than played.
    if (scheduler.schedulerPhase != SchedulerPhase.transientCallbacks) {
      _lastTick = null;
      return;
    }
    final Duration now = scheduler.currentFrameTimeStamp;
    final (Duration, double)? last = _lastTick;
    _lastTick = (now, controller.value);
    if (last == null || !controller.isCompleted) return;
    // The lap ends between two frames. Without the rest of this one, the car
    // would hesitate on the line.
    final double playedS = (now - last.$1).inMicroseconds / 1e6 * _speed;
    final double leftS = (1 - last.$2) * _realTime.inMicroseconds / 1e6;
    _overrunS = (playedS - leftS).clamp(0, _mostOverrunS * _speed);
  }

  /// How far through a lap the next one is made ready.
  static const double _prepareFrom = 0.3;

  /// A longer frame than this was a stall, which is not caught up.
  static const double _mostOverrunS = 0.05;

  PlaybackLap? get _nextReady {
    final int? next = _lapBeside(1);
    return next == null ? null : _ready[next];
  }

  /// Works out the next lap while there is time to. Whether it did.
  bool _prepareNext() {
    final int? next = _lapBeside(1);
    if (next == null || _ready.containsKey(next)) return false;
    return _work(next) != null;
  }

  /// [lapNumber] made ready, from what was kept if it was.
  PlaybackLap? _work(int lapNumber) {
    if (_ready[lapNumber] case final PlaybackLap kept) return kept;
    final List<StoredSample>? session = ref
        .read(sessionTelemetryProvider(widget.sessionId))
        .valueOrNull;
    if (session == null) return null;
    final DriveLine? from = _ready[lapNumber - 1]?.drive?.line;
    final PlaybackLap? lap = PlaybackLap.of(
      session,
      lapNumber,
      duration: ref
          .read(sessionLapsProvider(widget.sessionId))
          .valueOrNull
          ?.where((StoredLap l) => l.lapNumber == lapNumber)
          .firstOrNull
          ?.duration
          ?.duration,
      origin: _origin,
      scales: _scales ??= SessionScales.of(
        session,
        ref.read(playableLapsProvider(widget.sessionId)).toSet()
          ..add(lapNumber),
      ),
      drivenM: from == null ? 0 : from.drivenM + from.lengthM,
    );
    if (lap == null) return null;
    _origin ??= lap.positions.first;
    return _ready[lapNumber] = lap;
  }

  /// The replay ends with the lap when another follows it: waiting at the line
  /// for a slower ghost would stop the car between the two.
  Duration _replayTime(Duration ghostTime) =>
      _lapBeside(1) == null && ghostTime > _lapTime ? ghostTime : _lapTime;

  /// Changes how fast or how long the replay runs, without stopping it.
  void _setRate(AnimationController controller) {
    final bool wasPlaying = _playing;
    setPlaybackRate(controller, _realTime, _speed);
    if (wasPlaying) _play();
  }

  /// Holds the replay while [choose] covers it, so that the lap being chosen
  /// for is still the one playing afterwards. Returns whether it was running.
  Future<(T?, bool)> _whileHeld<T>(Future<T?> Function() choose) async {
    final bool wasPlaying = _playing;
    if (wasPlaying) {
      setState(() {
        _controller?.stop();
        _afterGlide = null;
      });
    }
    return (await choose(), wasPlaying);
  }

  /// [ghost] against this lap, worked out once for each pair.
  LapComparison _comparisonWith(GhostLap ghost) {
    final LapComparison? held = _comparison;
    if (held != null && identical(held.ghost, ghost)) return held;
    return _comparison = LapComparison.of(
      ghost,
      elapsedS: _relativeElapsedS,
      metres: _metres,
    );
  }

  LapComparison _comparisonOf(PlaybackLap lap, GhostLap ghost) {
    final LapComparison? held = _besideComparisons[lap.lapNumber];
    if (held != null && identical(held.ghost, ghost)) return held;
    return _besideComparisons[lap.lapNumber] = LapComparison.of(
      ghost,
      elapsedS: lap.elapsedS,
      metres: lap.metres,
    );
  }

  /// Built once for each lap, the first time its samples arrive — everything
  /// here is derived purely from the recording, which does not change while
  /// that lap is showing.
  void _ensureController(List<StoredSample> samples) {
    if (_controller != null || samples.length < 2) return;
    final PlaybackLap? lap = _work(_lapNumber);
    if (lap == null) return;
    _lap = lap;
    _ready.removeWhere((int n, _) => (n - _lapNumber).abs() > 1);
    _bounds ??= GeoBounds.fromPoints(_positions);
    _gapS = lap.gapS;
    _first ??= lap;
    _inks.removeWhere((int n, _) => !_ready.containsKey(n));
    _besideComparisons.removeWhere((int n, _) => !_ready.containsKey(n));

    final LapKey? ghostKey = _ghost;
    final int ghostMs = ghostKey == null
        ? 0
        : ref.read(ghostLapProvider(ghostKey)).valueOrNull?.durationMs ?? 0;
    _realTime = _replayTime(Duration(milliseconds: ghostMs));

    final AnimationController controller = AnimationController(
      vsync: this,
      // A replay is the content, not decoration. Sped up twentyfold, as a phone
      // set to remove animations would, it would race through the session.
      animationBehavior: AnimationBehavior.preserve,
    );
    setPlaybackRate(controller, _realTime, _speed);
    controller
      ..value = (_startsAtS * 1e6 / _realTime.inMicroseconds).clamp(0.0, 1.0)
      ..addListener(_onTick);
    _startsAtS = 0;
    _controller = controller;
    if (_autoPlay) _play();
  }

  /// What [shape] is drawn in: the time lost and gained to [ghost], or, with
  /// the lap on its own, whatever the driver colours the map by.
  List<LapInk> _inksOf(
    PlaybackLap lap,
    LapShape shape, {
    required AppPalette palette,
    required GhostLap? ghost,
    required String? channelId,
    required List<MiniSectorTone>? pace,
  }) {
    final Object from = (shape, palette, ghost, channelId, pace);
    final (Object, List<LapInk>)? held = _inks[lap.lapNumber];
    if (held != null && held.$1 == from) return held.$2;
    final List<LapInk> inks;
    if (ghost != null) {
      inks = <LapInk>[
        for (final LapTone tone in gapTones(
          ghost,
          shape: shape,
          metres: lap.metres,
          elapsedS: lap.elapsedS,
        ))
          (
            color: lapToneColor(palette, tone),
            // Orange and blue are close in brightness, so width says it too.
            wide: palette.colorSafe && tone == LapTone.lost,
          ),
      ];
    } else {
      final List<Color>? colors = _lineColors(
        lap,
        palette,
        channelId,
        onTiles: false,
        comparing: false,
      );
      LapInk inkOf(int sample) {
        if (colors != null) return (color: colors[sample], wide: false);
        if (pace == null || pace.isEmpty) {
          return (color: palette.accent, wide: false);
        }
        final MiniSectorTone tone =
            pace[lap.miniSectors[sample].clamp(0, pace.length - 1)];
        return (
          color: _paceColor(palette, tone),
          wide: palette.colorSafe && tone == MiniSectorTone.slower,
        );
      }

      inks = <LapInk>[
        for (final double m in shape.metres)
          if (LapAnalysis.bracketFor(lap.metres, m) case (
            final int i,
            final double t,
          ))
            inkOf(t < 0.5 ? i : i + 1),
      ];
    }
    _inks[lap.lapNumber] = (from, inks);
    return inks;
  }

  static Color _paceColor(AppPalette palette, MiniSectorTone tone) =>
      switch (tone) {
        MiniSectorTone.faster => palette.success,
        MiniSectorTone.slower => palette.danger,
        MiniSectorTone.best => palette.best,
        MiniSectorTone.neutral => palette.inkFaint,
      };

  /// When the car was [atM] metres into the lap.
  double _secondsAt(double atM, [PlaybackLap? lap]) {
    final List<double> metres = lap?.metres ?? _metres;
    final List<double> elapsedS = lap?.elapsedS ?? _relativeElapsedS;
    final (int i, double t) = LapAnalysis.bracketFor(metres, atM);
    return elapsedS[i] + (elapsedS[i + 1] - elapsedS[i]) * t;
  }

  /// [ghost] to be driven beside this lap, from the same origin.
  DriveLap? _driveOf(GhostLap ghost) {
    final (GhostLap, DriveLap?)? held = _ghostDrive;
    if (held != null && identical(held.$1, ghost)) return held.$2;
    final DriveLap? drive = DriveLap.from(
      motion: ghost.motion,
      values: ghost.values,
      origin: _origin!,
    );
    _ghostDrive = (ghost, drive);
    return drive;
  }

  void _showPreset(PlaybackPreset preset) {
    ref
        .read(playbackChannelsControllerProvider.notifier)
        .show(
          <String>[
            for (final PlaybackChannel c in preset.resolve(_available)) c.id,
          ],
          // Named even when there is no gap to plot, so that a preset takes it
          // down rather than keeping it for the next comparison.
          <PlaybackChannel>[..._available, PlaybackChannel.gap],
        );
  }

  /// Puts the driver's own graphs up, and opens the list to change them.
  Future<void> _pickGraphs(
    List<PlaybackChannel> shown,
    List<PlaybackChannel> offered,
  ) async {
    final PlaybackChannelsController controller = ref.read(
      playbackChannelsControllerProvider.notifier,
    );
    final List<String> own = <String>[
      for (final String id in controller.custom)
        if (offered.any((PlaybackChannel c) => c.id == id)) id,
    ];
    final List<String> picks = own.isEmpty
        ? <String>[for (final PlaybackChannel c in shown) c.id]
        : own;
    await controller.show(picks, offered);
    if (!mounted) return;
    await showPlaybackGraphSheet(
      context: context,
      available: offered,
      picks: picks,
      onChanged: (List<String> next) => controller.showCustom(next, offered),
    );
  }

  void _setFollowing(bool following) {
    setState(() => _letGo = false);
    ref.read(playbackViewProvider.notifier).setFollowing(following: following);
  }

  Future<void> _pickLap() async {
    final (int? lap, bool wasPlaying) = await _whileHeld(
      () => showLapListSheet(context: context, playing: _key),
    );
    if (!mounted) return;
    if (lap != null && lap != _lapNumber) {
      _showLap(lap, play: wasPlaying);
    } else if (wasPlaying) {
      setState(_play);
    }
  }

  /// Moves the playhead to [seconds] into the lap. A running replay runs on.
  void _seek(double seconds, {bool stop = false}) {
    final AnimationController? controller = _controller;
    if (controller == null) return;
    final bool wasPlaying = _playing;
    _afterGlide = null;
    controller.value = (seconds * 1e6 / _realTime.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    if (wasPlaying && !stop) _play();
    setState(() {});
  }

  /// Goes to the turn the screen was opened at, once it is known where that
  /// is. Perseus may not have found the turn in this lap, so then the driving
  /// line says where it begins.
  void _openAtTurn(List<LapTurn> turns, DrivingLine? line, LapTrace? trace) {
    final int? number = _opensAt;
    if (number == null || !mounted) return;
    for (final LapTurn turn in turns) {
      if (turn.number != number) continue;
      _opensAt = null;
      return _goTo(turn);
    }
    if (ref.read(sessionCornersProvider(widget.sessionId)).isLoading) return;
    for (final TurnStretch t in line?.turns ?? const <TurnStretch>[]) {
      final double? ms = t.number == number
          ? trace?.msAt(math.max(t.startM, t.apexM - _turnLeadM))
          : null;
      if (ms == null) continue;
      _opensAt = null;
      _seek(ms / 1000);
    }
  }

  /// Goes to just before [turn], and back to following the car.
  void _goTo(LapTurn turn) {
    if (!ref.read(playbackViewProvider).following) {
      ref.read(playbackViewProvider.notifier).setFollowing(following: true);
    }
    _letGo = false;
    _jumps++;
    _seekTurn(turn);
  }

  /// Puts the car just before [turn], and inside its stretch of the lap.
  void _seekTurn(LapTurn turn) => _seek(_leadIn(turn));

  double _leadIn(LapTurn turn) =>
      _secondsAt(math.max(turn.startM + 1, turn.apexM - _turnLeadM));

  /// Zooms the Graphs tab in on the car, or back out to the whole lap.
  void _zoomIn(bool close) {
    unawaited(close ? _zoom.forward() : _zoom.reverse());
    setState(() {});
  }

  /// Zooms in and runs the car along to [turn], so that the graphs arrive
  /// there rather than cut to it.
  void _glideTo(LapTurn turn) {
    final AnimationController? controller = _controller;
    if (controller == null) return;
    _zoomIn(true);
    if (MediaQuery.disableAnimationsOf(context)) return _seekTurn(turn);
    final bool resumes = _playing;
    final double to = (_leadIn(turn) * 1e6 / _realTime.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    setState(() => _afterGlide = resumes);
    controller
        .animateTo(to, duration: _zoom.duration, curve: Curves.easeInOutCubic)
        .then((_) {
          if (!mounted || controller != _controller || _afterGlide == null) {
            return;
          }
          final bool play = _afterGlide!;
          setState(() {
            _afterGlide = null;
            // Arriving counts as finishing, which this undoes.
            controller.value = to;
            if (play) _play();
          });
        });
  }

  Future<void> _pickGhost() async {
    final (({LapKey? ghost})? choice, bool wasPlaying) = await _whileHeld(
      () => showLapPickerSheet(
        context: context,
        replayed: _key,
        current: _ghost,
        clearLabel: context.strings.compareOff,
      ),
    );
    if (!mounted) return;
    if (wasPlaying) setState(_play);
    if (choice == null) return;
    final LapKey? key = choice.ghost;
    setState(() => _against = key);
    key == null ? _fitReplayTo(null) : await _loadGhost(key);
  }

  Future<void> _loadGhost(LapKey key) async {
    GhostLap? ghost;
    try {
      ghost = await ref.read(ghostLapProvider(key).future);
    } on Object {
      // Said by the notice, which watches the same provider.
    }
    if (mounted && _ghost == key) _fitReplayTo(ghost);
  }

  /// Runs the replay until both cars are home, holding the playhead's moment.
  void _fitReplayTo(GhostLap? ghost) {
    final AnimationController? controller = _controller;
    if (controller == null) return;
    final Duration total = _replayTime(
      Duration(milliseconds: ghost?.durationMs ?? 0),
    );
    if (total == _realTime) return;
    final bool wasPlaying = _playing;
    final double at = controller.value * _realTime.inMicroseconds;
    setState(() {
      _realTime = total;
      controller.value = (at / total.inMicroseconds).clamp(0.0, 1.0);
      _setRate(controller);
      if (wasPlaying) _play();
    });
  }

  void _togglePlayback() {
    final AnimationController? controller = _controller;
    if (controller == null) return;
    if (_afterGlide case final bool resumes) {
      setState(() => _afterGlide = !resumes);
      return;
    }
    if (controller.isCompleted) {
      controller.value = 0;
      _play();
    } else if (controller.isAnimating) {
      controller.stop();
    } else {
      _play();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final LapKey key = _key;

    final AsyncValue<StoredSession?> session = ref.watch(
      sessionByIdProvider(widget.sessionId),
    );
    final AsyncValue<List<StoredSample>> samplesAsync = ref.watch(
      sessionLapSamplesProvider(key),
    );
    final AsyncValue<List<StoredLap>> lapsAsync = ref.watch(
      sessionLapsProvider(widget.sessionId),
    );
    final AsyncValue<LapPlaybackAnalysis> analysisAsync = ref.watch(
      lapPlaybackAnalysisProvider(key),
    );
    final ApiSessionDelta? gapDelta = ref
        .watch(lapGapDeltaProvider(key))
        .valueOrNull;

    final StoredSession? sessionValue = session.valueOrNull;
    final List<StoredSample>? samples = samplesAsync.valueOrNull;
    final StoredLap? lap = lapsAsync.valueOrNull
        ?.where((StoredLap l) => l.lapNumber == _lapNumber)
        .firstOrNull;
    // Before the app bar, whose Display button needs the lap's channels.
    if (samples != null) _ensureController(samples);

    final LapKey? ghostKey = _ghost;
    final ComparedLap? ghostName = ghostKey == null
        ? null
        : watchComparedLap(
            ref,
            strings,
            here: widget.sessionId,
            other: ghostKey,
          );

    return RlScaffold(
      appBar: RlAppBar(
        title: sessionValue?.trackName ?? strings.sessionsUnknownTrack,
        content: PlaybackHeader(
          lapNumber: _lapNumber,
          lapTime: lap?.duration,
          against: ghostName,
          againstTime: switch (ghostKey) {
            final LapKey key =>
              ref
                  .watch(sessionLapsProvider(key.sessionId))
                  .valueOrNull
                  ?.where((StoredLap l) => l.lapNumber == key.lapNumber)
                  .firstOrNull
                  ?.duration,
            null => null,
          },
          onChooseLap: _pickLap,
          onCompare: _controller == null ? null : _pickGhost,
        ),
        showTitle: false,
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const RlGlyph(RlGlyphs.sliders, size: 18),
            semanticLabel: strings.playbackDisplayTitle,
            onPressed: _available.isEmpty
                ? null
                : () => showPlaybackChannelSheet(
                    context: context,
                    available: _available,
                  ),
          ),
        ],
      ),
      body: switch (samplesAsync) {
        AsyncValue<List<StoredSample>>(
          hasError: true,
          hasValue: false,
          :final Object? error,
        ) =>
          RlFailureState(
            error: error,
            onRetry: () => retrySavedSession(ref, widget.sessionId),
          ),
        AsyncLoading<List<StoredSample>>() => const SizedBox.shrink(),
        _ when samples == null || samples.length < 2 => RlEmptyState(
          icon: Icons.map_outlined,
          title: strings.lapPlaybackEmptyTitle,
          message: strings.lapPlaybackEmptyBody,
        ),
        _ => _buildPlayback(
          strings: strings,
          units: units,
          lap: lap,
          analysis: analysisAsync.valueOrNull,
          gapDelta: gapDelta,
          ghostName: ghostName,
        ),
      },
    );
  }

  /// What Perseus measured of [key], placed on that lap's own samples.
  List<LapTurn> _turnsOf(
    LapKey key, {
    required List<double> metres,
    required List<double?>? speeds,
  }) {
    final ApiSessionCorners? corners = ref
        .watch(sessionCornersProvider(key.sessionId))
        .valueOrNull;
    if (corners == null || speeds == null) return const <LapTurn>[];
    return lapTurns(
      corners: corners.corners.where(
        (ApiLapCorner c) => c.lapNumber == key.lapNumber,
      ),
      metres: metres,
      speeds: speeds,
    );
  }

  Widget _buildPlayback({
    required AppStrings strings,
    required UnitSystem units,
    required StoredLap? lap,
    required LapPlaybackAnalysis? analysis,
    required ApiSessionDelta? gapDelta,
    required ComparedLap? ghostName,
  }) {
    final AnimationController? controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    final PlaybackView view = ref.watch(playbackViewProvider);
    final PlaybackTab tab = _tab ?? ref.watch(playbackTabProvider);
    final bool following = view.following && !_letGo;
    final LapKey? ghostKey = _ghost;
    final AsyncValue<GhostLap?>? ghostAsync = ghostKey == null
        ? null
        : ref.watch(ghostLapProvider(ghostKey));
    final GhostLap? ghost = ghostAsync?.valueOrNull;
    final LapComparison? comparison = ghost == null
        ? null
        : _comparisonWith(ghost);
    // Settled with nothing to draw: the download failed, or it has no line.
    final bool ghostMissing =
        ghostAsync != null && !ghostAsync.isLoading && ghost == null;
    final List<LapTurn> turns = _turnsOf(
      _key,
      metres: _metres,
      speeds: _values[PlaybackChannel.speedId],
    );
    final List<LapTurn> otherTurns = ghost == null || ghostKey == null
        ? const <LapTurn>[]
        : _turnsOf(
            ghostKey,
            metres: <double>[
              for (final double share in ghost.shares) share * ghost.lengthM,
            ],
            speeds: ghost.values[PlaybackChannel.speedId],
          );
    // The laps driven straight before and after this one. Everything about the
    // next is asked for here, so that it is in by the time the car gets there.
    final PlaybackLap here = _lap!;
    final PlaybackLap? next = _nextReady;
    if (next != null) {
      final LapKey nextKey = _keyOf(next);
      ref
        ..watch(lapGapDeltaProvider(nextKey))
        ..watch(lapPlaybackAnalysisProvider(nextKey));
      if (ghostKey != null) ref.watch(lapTraceProvider(nextKey));
    }
    final PlaybackLap? after = here.rollsInto(next) ? next : null;
    final PlaybackLap? kept = _ready[_lapNumber - 1];
    final PlaybackLap? before = kept != null && kept.rollsInto(here)
        ? kept
        : null;
    List<LapTurn> turnsOf(PlaybackLap? lap) => lap == null
        ? const <LapTurn>[]
        : _turnsOf(
            _keyOf(lap),
            metres: lap.metres,
            speeds: lap.values[PlaybackChannel.speedId],
          );
    final List<LapTurn> nextTurns = turnsOf(after);
    // Nothing is compared on the compared lap itself.
    LaneNeighbour? laneBeside(PlaybackLap? lap) => lap == null
        ? null
        : (
            lap: lap,
            comparison: ghost == null || ghostKey == _keyOf(lap)
                ? null
                : _comparisonOf(lap, ghost),
          );
    final LaneNeighbour? laneBefore = laneBeside(before);
    final LaneNeighbour? laneAfter = laneBeside(after);
    // Only a comparison needs them.
    final DrivingLine? drivingLine = ghostKey == null
        ? null
        : ref.watch(sessionDrivingLineProvider(widget.sessionId));
    final LapTrace? trace = ghostKey == null
        ? null
        : ref.watch(lapTraceProvider(_key)).valueOrNull;
    final LapTrace? otherTrace = ghostKey == null
        ? null
        : ref.watch(lapTraceProvider(ghostKey)).valueOrNull;
    if (_opensAt != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openAtTurn(turns, drivingLine, trace),
      );
    }
    final String? mapChannelId = ref.watch(playbackMapChannelProvider);
    List<Color>? lineColorsOf(PlaybackLap lap) => _lineColors(
      lap,
      context.palette,
      mapChannelId,
      onTiles: view.onMap,
      comparing: ghost != null,
    );
    final List<MiniSectorTone> tones =
        analysis?.tones ?? const <MiniSectorTone>[];
    final _MapLine wholeLine = (
      positions: _positions,
      metres: _metres,
      elapsedS: _relativeElapsedS,
      turns: turns,
      colors: lineColorsOf(here),
      miniSectors: here.miniSectors,
      tones: tones,
    );

    /// The line around the start line, of the two laps that meet there.
    _MapLine? joined(PlaybackLap? a, PlaybackLap? b) {
      if (a == null || b == null) return null;
      final bool leaving = identical(a, here);
      final PlaybackLap other = leaving ? b : a;
      final LapStretch stretch = leaving
          ? LapStretch.leaving(a, turns, b, nextTurns)
          : LapStretch.joining(a, turnsOf(a), b, turns);
      final List<Color>? own = wholeLine.colors;
      final List<Color>? others = lineColorsOf(other);
      List<MiniSectorTone> filled(List<MiniSectorTone>? of) =>
          of == null || of.isEmpty
          ? List<MiniSectorTone>.filled(
              LapAnalysis.miniSectorDivisions,
              MiniSectorTone.neutral,
            )
          : of;
      final List<MiniSectorTone> otherTones = filled(
        ref
            .watch(lapPlaybackAnalysisProvider(_keyOf(other)))
            .valueOrNull
            ?.tones,
      );
      final List<MiniSectorTone> first = leaving ? filled(tones) : otherTones;
      return (
        positions: stretch.positions,
        metres: stretch.metres,
        elapsedS: stretch.elapsedS,
        turns: stretch.turns,
        colors: own == null || others == null
            ? null
            : leaving
            ? stretch.join(own, others)
            : stretch.join(others, own),
        miniSectors: stretch.join(a.miniSectors, <int>[
          for (final int i in b.miniSectors) i + first.length,
        ]),
        tones: <MiniSectorTone>[
          ...first,
          if (leaving) ...otherTones else ...filled(tones),
        ],
      );
    }

    final bool onLine = tab == PlaybackTab.line && following;
    final _MapLine? leavingLine = onLine ? joined(here, after) : null;
    final _MapLine? joiningLine = onLine ? joined(before, here) : null;
    final bool showsPhases =
        ghost == null &&
        _phases != null &&
        mapChannelId != playbackMapPace &&
        !_values.containsKey(mapChannelId);
    // In the driver's order, which they set by dragging the lanes.
    final List<String> chosen = ref.watch(playbackChannelsControllerProvider);
    final List<PlaybackPreset> presets = <PlaybackPreset>[
      for (final PlaybackPreset preset in PlaybackPreset.forLap)
        if (preset.resolve(_available).isNotEmpty) preset,
    ];
    final List<PlaybackChannel> offered = <PlaybackChannel>[
      ..._available,
      if (ghost != null) PlaybackChannel.gap,
    ];
    final List<PlaybackChannel> selected =
        !ref.watch(playbackGraphsChosenProvider) && presets.isNotEmpty
        ? presets.first.resolve(_available)
        : shownChannels(chosen, offered);
    final PlaybackPreset? preset = presets
        .where(
          (PlaybackPreset p) =>
              setEquals(p.resolve(_available).toSet(), selected.toSet()),
        )
        .firstOrNull;
    final LapShape? shape = _shape;
    final List<LapInk> inks = shape == null
        ? const <LapInk>[]
        : _inksOf(
            here,
            shape,
            palette: context.palette,
            ghost: ghost,
            channelId: mapChannelId,
            pace: analysis?.tones,
          );
    List<LaneTurn> laneTurnsOf(
      PlaybackLap lap,
      List<LapTurn> turns,
      double fromS,
    ) => <LaneTurn>[
      for (final LapTurn turn in turns)
        (number: turn.number, atS: fromS + _secondsAt(turn.apexM, lap)),
    ];
    final LaneGuide guide = LaneGuide(
      turns: laneTurnsOf(here, turns, 0),
      before: before == null
          ? const <LaneTurn>[]
          : laneTurnsOf(before, turnsOf(before), -before.elapsedS.last),
      after: after == null
          ? const <LaneTurn>[]
          : laneTurnsOf(after, nextTurns, _relativeElapsedS.last),
      onTurn: (int number) =>
          _glideTo(turns.firstWhere((LapTurn t) => t.number == number)),
    );

    /// The Graphs tab's track around the start line, close up.
    ({LapShape shape, List<LapInk> inks, List<LapTurn> turns})? joinedShape(
      PlaybackLap? a,
      PlaybackLap? b,
    ) {
      final LapShape? from = a?.shape;
      final LapShape? to = b?.shape;
      if (a == null || b == null || from == null || to == null) return null;
      final bool leaving = identical(a, here);
      final double reach = LapStretch.reachOf(a, b);
      final double fromM = leaving ? reach : a.metres.last - reach;
      final double toM = leaving ? reach : b.metres.last - reach;
      List<LapInk> inksOf(PlaybackLap lap, LapShape shape) =>
          identical(lap, here)
          ? inks
          : _inksOf(
              lap,
              shape,
              palette: context.palette,
              ghost: ghostKey == _keyOf(lap) ? null : ghost,
              channelId: mapChannelId,
              pace: ref
                  .watch(lapPlaybackAnalysisProvider(_keyOf(lap)))
                  .valueOrNull
                  ?.tones,
            );
      return (
        shape: LapShape.across(
          from,
          to,
          aFromM: leaving ? 0 : -a.metres.last,
          fromM: fromM,
          toM: toM,
        ),
        inks: LapShape.join(
          from,
          to,
          inksOf(a, from),
          inksOf(b, to),
          fromM: fromM,
          toM: toM,
        ),
        turns: leaving
            ? LapStretch.leaving(a, turns, b, nextTurns).turns
            : LapStretch.joining(a, turnsOf(a), b, turns).turns,
      );
    }

    final bool onGraphs = tab == PlaybackTab.graphs;
    final ({LapShape shape, List<LapInk> inks, List<LapTurn> turns})?
    leavingShape = onGraphs ? joinedShape(here, after) : null;
    final ({LapShape shape, List<LapInk> inks, List<LapTurn> turns})?
    joiningShape = onGraphs ? joinedShape(before, here) : null;
    final PlaybackChannel? mapChannel = ghost != null
        ? null
        : _available
              .where((PlaybackChannel c) => c.id == mapChannelId)
              .firstOrNull;
    final ChannelRamp? ramp = switch ((
      mapChannel,
      _rangeOf(here, mapChannelId),
    )) {
      (final PlaybackChannel channel, (final double low, final double high)) =>
        (
          name: channel.name,
          low: playbackReading(channel, low, units),
          high:
              '${playbackReading(channel, high, units)} '
                      '${channel.unitFor(units)}'
                  .trimRight(),
        ),
      _ => null,
    };
    LapTurn numbered(int number) =>
        turns.firstWhere((LapTurn t) => t.number == number);

    // Watched, so that the buttons wake when the laps arrive.
    ref.watch(playableLapsProvider(widget.sessionId));
    final int? previousLap = _lapBeside(-1);
    final int? nextLap = _lapBeside(1);

    final DriveLap? drive = here.drive?.between(before?.drive, after?.drive);
    final DriveLap? ghostDrive = ghost == null ? null : _driveOf(ghost);
    final Widget presetBar = PlaybackPresetBar(
      presets: presets,
      selected: preset,
      onPreset: _showPreset,
      onCustom: () => _pickGraphs(selected, offered),
    );

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[controller, _zoom]),
      builder: (BuildContext context, Widget? _) {
        final AppPalette palette = context.palette;
        // Real time, not the controller's duration, which shrinks with speed.
        final double totalSeconds = _realTime.inMicroseconds / 1e6;
        final double replayS = controller.value * totalSeconds;
        final double lapSeconds = _lapTime.inMicroseconds / 1e6;
        // The car waits at the line while a slower ghost finishes.
        final bool finished = replayS >= lapSeconds;
        final double liveElapsedS = finished ? lapSeconds : replayS;

        final (int index, double fraction) = LapAnalysis.bracketFor(
          _relativeElapsedS,
          liveElapsedS,
        );

        // The playhead's share of the lap's distance, read off the delta grid
        // at the same share. Both span one lap, so the two line up closely
        // enough for a readout without a second projection onto the racing
        // line.
        final double share = _metres.last <= 0
            ? 0
            : (_metres[index] +
                      (_metres[index + 1] - _metres[index]) * fraction) /
                  _metres.last;
        final double? gapMs = switch (gapDelta) {
          _ when ghost != null =>
            finished
                ? (_lapTime.inMilliseconds - ghost.durationMs).toDouble()
                : ghost.gapMsAt(share: share, seconds: liveElapsedS),
          // Never the session best's gap under the ghost's name.
          _ when ghostKey != null => null,
          // At the line the gap is the lap times' difference, exactly. The
          // grid only spans the distance both laps covered, so its last point
          // can miss a few tenths either side of the line.
          final ApiSessionDelta delta when finished =>
            (delta.durationMs - delta.reference.durationMs).toDouble(),
          final ApiSessionDelta delta when _metres.last > 0 =>
            delta.deltaMs[(share * (delta.deltaMs.length - 1)).round().clamp(
              0,
              delta.deltaMs.length - 1,
            )],
          _ => null,
        };
        final double atM =
            _metres[index] + (_metres[index + 1] - _metres[index]) * fraction;
        final bool closed = lap?.isClosed ?? false;
        final LapTurn? turn = turnAt(turns, atM);
        final double zoom = Curves.easeInOutCubic.transform(_zoom.value);
        final Widget clock = _Clock(elapsedS: liveElapsedS, gapMs: gapMs);

        // Followed near the start line, the map shows the two laps that meet
        // there. The whole track is only ever this lap.
        final bool leaving =
            after != null &&
            atM > _metres.last - LapStretch.reachOf(here, after);
        final bool joining =
            !leaving &&
            before != null &&
            atM < LapStretch.reachOf(before, here);
        final _MapLine? joinedLine = leaving
            ? leavingLine
            : joining
            ? joiningLine
            : null;
        final ({LapShape shape, List<LapInk> inks, List<LapTurn> turns})?
        shapeHere = zoom == 0
            ? null
            : leaving
            ? leavingShape
            : joining
            ? joiningShape
            : null;
        final _MapLine mapLine = joinedLine ?? wholeLine;
        final bool mapCloses = closed && joinedLine == null;

        LapLinePainter linePainter(List<Offset> points) => LapLinePainter(
          points: points,
          relativeElapsedS: mapLine.elapsedS,
          miniSectorIndexForPoint: mapLine.miniSectors,
          tones: mapLine.tones,
          liveElapsedS: liveElapsedS,
          closed: mapCloses,
          widenSlower: palette.colorSafe,
          lineColorFor: (MiniSectorTone tone) => _paceColor(palette, tone),
          neutralColor: palette.inkFaint,
          carColor: view.onMap ? palette.mapLap : palette.accent,
          pointColors: mapLine.colors,
          casing: view.onMap ? palette.mapCasing : null,
        );

        return PlaybackViewport(
          builder: (BuildContext context, double height) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.sm,
                  AppSpacing.gutter,
                  AppSpacing.sm,
                ),
                child: RlSegmented(
                  semanticLabel: strings.playbackViewLabel,
                  segments: <RlSegment>[
                    RlSegment(label: strings.playbackViewDrive),
                    RlSegment(label: strings.playbackViewLine),
                    RlSegment(label: strings.playbackViewGraphs),
                  ],
                  selectedIndex: tab.index,
                  onSelected: (int i) {
                    setState(() => _tab = null);
                    ref
                        .read(playbackTabProvider.notifier)
                        .show(PlaybackTab.values[i]);
                  },
                ),
              ),
              if (ghostMissing)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    0,
                    AppSpacing.gutter,
                    AppSpacing.sm,
                  ),
                  child: switch (ghostAsync.error) {
                    null => RlNotice(message: strings.compareUnavailable),
                    final Object error => RlNotice(
                      message: AppFailure.of(error).describe(strings),
                      actionLabel: strings.actionTryAgain,
                      onAction: () => unawaited(
                        retrySavedSession(ref, ghostKey!.sessionId),
                      ),
                    ),
                  },
                ),
              Expanded(
                child: switch (tab) {
                  PlaybackTab.drive when drive == null =>
                    const SizedBox.shrink(),
                  PlaybackTab.drive => PlaybackDriveView(
                    lap: drive!,
                    seconds: liveElapsedS,
                    phases: _phases,
                    turns: turns,
                    nextTurns: nextTurns,
                    turn: turn,
                    gapMs: gapMs,
                    rival: ghostDrive == null
                        ? null
                        : (
                            lap: ghostDrive,
                            seconds: replayS,
                            corner: otherTurns
                                .where((LapTurn t) => t.number == turn?.number)
                                .firstOrNull
                                ?.corner,
                          ),
                    units: units,
                    presets: presetBar,
                    // The gap is already beside the clock there.
                    graphs: <PlaybackChannel>[
                      for (final PlaybackChannel c in selected)
                        if (c.id != PlaybackChannel.gapId) c,
                    ],
                    inks: inks,
                  ),
                  PlaybackTab.line => PlaybackLineView(
                    map: PlaybackGroundMap(
                      positions: mapLine.positions,
                      bounds: _bounds,
                      showTiles: view.onMap,
                      follow: following
                          ? followPoint(
                              mapLine.positions,
                              mapLine.metres,
                              atM,
                              closed: mapCloses,
                            )
                          : null,
                      followId: _jumps,
                      followZoom: _lineZoom,
                      onFollowReleased: () => setState(() => _letGo = true),
                      painterFor: linePainter,
                      underlayFor: ghost == null
                          ? null
                          : (MapCamera camera) => GhostLapPainter(
                              points: <Offset>[
                                for (final GeoPoint p in ghost.positions)
                                  camera.toScreen(p),
                              ],
                              car: camera.toScreen(ghost.positionAt(replayS)),
                              ink: view.onMap
                                  ? palette.mapCompareLap
                                  : palette.compareLap,
                              fill: palette.surface,
                              casing: view.onMap ? palette.mapCasing : null,
                            ),
                      labelsFor: turns.isEmpty
                          ? null
                          : (MapCamera camera) => turnLabels(
                              context,
                              camera: camera,
                              positions: mapLine.positions,
                              turns: mapLine.turns,
                              current: turn,
                              ghost: ghost,
                              ghostTurns: otherTurns,
                              units: units,
                              whole: !following,
                            ),
                      onTap: following || turns.isEmpty
                          ? null
                          : (Offset at, List<Offset> points) {
                              final LapTurn? tapped = turnNear(
                                at,
                                points: points,
                                turns: turns,
                              );
                              if (tapped != null) _goTo(tapped);
                            },
                    ),
                    mapControl: PlaybackMapToggle(
                      onMap: view.onMap,
                      onChanged: (bool onMap) => ref
                          .read(playbackViewProvider.notifier)
                          .setOnMap(onMap: onMap),
                    ),
                    legend: PlaybackLegend(
                      lap: ghost == null
                          ? null
                          : strings.sessionSummaryLapNumber(_lapNumber),
                      other: ghost == null ? null : ghostName,
                      showsPhases: showsPhases,
                      ramp: ramp,
                      onTiles: view.onMap,
                    ),
                    clock: clock,
                    following: following,
                    onFollowing: _setFollowing,
                    turn: turn == null
                        ? null
                        : TurnPanel(
                            corner: turn.corner,
                            comparing: ghost != null,
                            other: otherTurns
                                .where((LapTurn t) => t.number == turn.number)
                                .firstOrNull
                                ?.corner,
                            costMs: turnCostMs(
                              turn.number,
                              line: drivingLine,
                              lap: trace,
                              other: otherTrace,
                            ),
                            onPrevious: () => _goTo(_beside(turns, turn, -1)),
                            onNext: () => _goTo(_beside(turns, turn, 1)),
                          ),
                  ),
                  PlaybackTab.graphs => PlaybackGraphsView(
                    map: shape == null
                        ? null
                        : LapShapeView(
                            shape: shapeHere?.shape ?? shape,
                            frame: _first?.shape,
                            inks: shapeHere?.inks ?? inks,
                            atM: atM,
                            zoom: zoom,
                            closeM: (_first!.metres.last * _closeShare).clamp(
                              _leastCloseM,
                              _mostCloseM,
                            ),
                            turns: shapeHere?.turns ?? turns,
                            // A turn of the lap either side is not this lap's
                            // to go to.
                            onTurn: (LapTurn t) {
                              if (t.apexM < 0 || t.apexM > _metres.last) return;
                              _glideTo(numbered(t.number));
                            },
                            semanticLabel: strings.playbackLapShape,
                          ),
                    legend: ghost != null
                        ? const LapToneKey(
                            tones: <LapTone>[LapTone.lost, LapTone.gained],
                          )
                        : PlaybackLegend(
                            lap: null,
                            other: null,
                            showsPhases: showsPhases,
                            ramp: ramp,
                            onTiles: false,
                          ),
                    place: turn == null
                        ? null
                        : strings.turnNumber(turn.number),
                    costMs: ghost == null || turn == null
                        ? null
                        : turnCostMs(
                            turn.number,
                            line: drivingLine,
                            lap: trace,
                            other: otherTrace,
                          ),
                    following: _zoom.isForwardOrCompleted,
                    onFollowing: _zoomIn,
                    presets: presetBar,
                    laneCount: selected.length,
                    splits:
                        ghost == null || ghostKey == null || ghostName == null
                        ? null
                        : ComparisonSplits(
                            lap: _key,
                            other: ghostKey,
                            otherName: ghostName,
                          ),
                    lanes: PlaybackLanes(
                      channels: selected,
                      values: _values,
                      elapsedS: _relativeElapsedS,
                      gapS: _gapS,
                      progress: liveElapsedS / lapSeconds,
                      index: index,
                      fraction: fraction,
                      comparison: comparison,
                      // Three fill a tall phone, and one does not fill it
                      // alone.
                      maxPlotHeight: 180,
                      windowS: zoom == 0
                          ? null
                          : _windowS(
                              _relativeElapsedS.last,
                              _first!.elapsedS.last,
                              zoom,
                            ),
                      gapMs: ghost == null ? null : gapMs,
                      guide: guide,
                      ranges:
                          _scales?.ranges ?? const <String, (double, double)>{},
                      before: laneBefore,
                      after: laneAfter,
                      overrun: zoom,
                      onScrub: (double value) =>
                          _seek(value.clamp(0.0, 1.0) * lapSeconds, stop: true),
                    ),
                  ),
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutter,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
                    _LapStepButton(
                      icon: Icons.skip_previous_rounded,
                      semanticLabel: strings.lapPlaybackPreviousLap,
                      lapNumber: previousLap,
                      onLap: _showLap,
                    ),
                    RlIconButton(
                      icon: Icon(
                        _playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: palette.ink,
                      ),
                      semanticLabel: _playing
                          ? strings.lapPlaybackPause
                          : strings.lapPlaybackPlay,
                      onPressed: _togglePlayback,
                    ),
                    _LapStepButton(
                      icon: Icons.skip_next_rounded,
                      semanticLabel: strings.lapPlaybackNextLap,
                      lapNumber: nextLap,
                      onLap: _showLap,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: RlScrubber(
                        progress: controller.value,
                        onScrubStart: () {
                          _afterGlide = null;
                          controller.stop();
                        },
                        onScrub: (double value) =>
                            setState(() => controller.value = value),
                        onScrubEnd: () {
                          if (controller.value < 1) _play();
                        },
                        semanticLabel: strings.lapPlaybackTimelineLabel,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    PlaybackSpeedChip(
                      speed: _speed,
                      onChanged: (double speed) => setState(() {
                        _speed = speed;
                        _setRate(controller);
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The turn [step] away from [turn], round the end of the lap.
  static LapTurn _beside(List<LapTurn> turns, LapTurn turn, int step) =>
      turns[(turns.indexOf(turn) + step) % turns.length];

  /// One colour per point, or null to colour by pace. Two laps are told apart
  /// by colour, so then the line is all one.
  List<Color>? _lineColors(
    PlaybackLap of,
    AppPalette palette,
    String? channelId, {
    required bool onTiles,
    required bool comparing,
  }) {
    final Color lap = onTiles ? palette.mapLap : palette.accent;
    if (comparing) return List<Color>.filled(of.positions.length, lap);
    // A saved channel this lap never recorded falls back to the default.
    if (of.values.containsKey(channelId)) {
      return _mapLineColors(of, palette, channelId);
    }
    final List<DrivePhase>? phases = of.phases;
    if (phases == null || channelId == playbackMapPace) return null;
    return <Color>[
      for (final DrivePhase phase in phases)
        phaseColor(palette, phase, onTiles: onTiles),
    ];
  }

  /// A channel's lowest and highest readings on this lap.
  (double, double)? _rangeOf(PlaybackLap of, String? channelId) {
    double min = double.infinity;
    double max = double.negativeInfinity;
    for (final double? v in of.values[channelId] ?? const <double?>[]) {
      if (v == null || v.isNaN || v.isInfinite) continue;
      if (v < min) min = v;
      if (v > max) max = v;
    }
    return min == double.infinity ? null : (min, max);
  }

  /// One colour per point when a channel paints the map line.
  ///
  /// Scaled to the channel's own range across this lap rather than to any
  /// absolute figure: a lap that never left third gear should still show where
  /// the revs were highest, and there is no universal "hot" for a channel a
  /// driver typed in themselves.
  List<Color>? _mapLineColors(
    PlaybackLap of,
    AppPalette palette,
    String? channelId,
  ) {
    final List<double?>? values = of.values[channelId];
    final (double, double)? range = _rangeOf(of, channelId);
    if (values == null || range == null) return null;
    final (double min, double max) = range;
    final double span = max - min;
    return <Color>[
      for (final double? v in values)
        v == null || v.isNaN || v.isInfinite || span == 0
            ? palette.inkFaint
            : Color.lerp(
                palette.channelRampCool,
                palette.channelRampHot,
                (v - min) / span,
              )!,
    ];
  }
}

/// What the map draws of the line: a whole lap, or the two that meet at the
/// start line.
typedef _MapLine = ({
  List<GeoPoint> positions,
  List<double> metres,
  List<double> elapsedS,
  List<LapTurn> turns,
  List<Color>? colors,
  List<int> miniSectors,
  List<MiniSectorTone> tones,
});

/// Goes to the lap before or after. Dimmed when there is none.
class _LapStepButton extends StatelessWidget {
  const _LapStepButton({
    required this.icon,
    required this.semanticLabel,
    required this.lapNumber,
    required this.onLap,
  });

  final IconData icon;
  final String semanticLabel;
  final int? lapNumber;
  final ValueChanged<int> onLap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int? lapNumber = this.lapNumber;
    return RlIconButton.plain(
      icon: Icon(
        icon,
        size: 26,
        color: lapNumber == null ? palette.inkFaint : palette.ink,
      ),
      semanticLabel: semanticLabel,
      onPressed: lapNumber == null ? null : () => onLap(lapNumber),
    );
  }
}

/// The time into the lap, and the gap to the other lap when there is one.
class _Clock extends StatelessWidget {
  const _Clock({required this.elapsedS, required this.gapMs});

  final double elapsedS;
  final double? gapMs;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? gapMs = this.gapMs;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          label: context.strings.lapPlaybackTime,
          child: Text(
            LapTime.fromMilliseconds((elapsedS * 1000).round()).shortLabel,
            style: AppTypography.numeric(size: 17, color: palette.ink),
          ),
        ),
        if (gapMs != null) ...<Widget>[
          const SizedBox(width: AppSpacing.sm),
          Semantics(
            label: context.strings.lapPlaybackGap,
            child: Text(
              LapTime.fromMilliseconds(
                gapMs.round(),
              ).deltaLabel(const LapTime.zero()),
              style: AppTypography.numeric(
                size: 17,
                color: deltaInk(palette, gapMs),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
