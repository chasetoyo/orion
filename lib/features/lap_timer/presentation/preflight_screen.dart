import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/obd/obd_collector.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import '../../../widgets/rl_activity_dots.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../devices/presentation/widgets/bluetooth_gate.dart';
import '../application/lap_timer_state.dart';
import '../application/location_access.dart';
import '../application/session_readiness.dart';
import '../application/session_recorder.dart';
import 'stopwatch_screen.dart';
import 'widgets/ready_tile.dart';

/// Waits for GPS and the OBD-II adapter to send real data, then opens the
/// stopwatch.
///
/// A row is only checked by data, never by a connection: an adapter is linked
/// long before the car it is plugged into answers. The recorder holds both
/// connections from here on, so nothing restarts when the stopwatch opens.
class PreflightScreen extends ConsumerStatefulWidget {
  const PreflightScreen({required this.setup, super.key});

  static Route<void> route(LapTimerSetup setup) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'preflight'),
      fullscreenDialog: true,
      builder: (_) => PreflightScreen(setup: setup),
    );
  }

  /// How long the finished checks stay up before the stopwatch replaces them.
  static const Duration readyHold = Duration(milliseconds: 600);

  final LapTimerSetup setup;

  @override
  ConsumerState<PreflightScreen> createState() => _PreflightScreenState();
}

class _PreflightScreenState extends ConsumerState<PreflightScreen> {
  late final bool _hasObd = canCollectObd(
    ref.read(pairedObdAdapterProvider),
    ref.read(obdChannelsProvider),
  );

  /// How long an input may stay quiet before its switch is worth mentioning.
  static const Duration _switchPatience = Duration(seconds: 10);

  bool _skipObd = false;
  bool _isLate = false;
  Timer? _hold;
  Timer? _patience;

  SessionRecorder get _recorder => ref.read(sessionRecorderProvider.notifier);

  @override
  void initState() {
    super.initState();
    _patience = Timer(_switchPatience, () => setState(() => _isLate = true));
    final SessionReadiness shown = ref.read(sessionReadinessProvider);
    debugPrint(
      'Orion: Start pressed, timer showed GPS ${shown.gps.state.name}, '
      'OBD ${shown.vehicle.state.name}',
    );
    // After the frame: a provider cannot change while the tree is building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_recorder.prepare());
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    _patience?.cancel();
    super.dispose();
  }

  bool _isReady(LapTimerState state) =>
      state.phase == LapTimerPhase.preparing &&
      state.gpsLink == GpsLinkState.live &&
      (!_hasObd || _skipObd || state.obdLink == ObdLinkState.live);

  /// Starts the hold when everything is ready, and drops it if a signal goes.
  void _check(LapTimerState state) {
    if (!_isReady(state)) {
      _hold?.cancel();
      _hold = null;
      return;
    }
    _hold ??= Timer(PreflightScreen.readyHold, () {
      if (!mounted) return;
      unawaited(
        Navigator.of(
          context,
        ).pushReplacement(StopwatchScreen.route(widget.setup)),
      );
    });
  }

  Future<void> _usePhone() {
    ref
        .read(gpsSourcePreferenceProvider.notifier)
        .useForSession(GpsSourcePreference.phone);
    return _recorder.prepare();
  }

  void _skip() {
    setState(() => _skipObd = true);
    _check(ref.read(sessionRecorderProvider));
  }

  Future<void> _clearLocation(ReadyBlocker blocker) async {
    await clearLocationBlock(ref.read(locationServiceProvider), blocker);
    if (mounted) ref.invalidate(locationAvailabilityProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<LapTimerState>(
      sessionRecorderProvider,
      (_, LapTimerState state) => _check(state),
    );

    final AppStrings strings = context.strings;
    final LapTimerState state = ref.watch(sessionRecorderProvider);
    final SessionReadiness readiness = ref.watch(sessionReadinessProvider);
    final ReadySlot gps = readiness.gps;
    final ReadySlot vehicle = readiness.vehicle;
    final bool gpsLive = state.gpsLink == GpsLinkState.live;
    final bool obdLive = state.obdLink == ObdLinkState.live;

    final ReadyBlocker? location = !gpsLive && isLocationBlocker(gps.blocker)
        ? gps.blocker
        : null;
    final ReadyBlocker? bluetooth = !gpsLive && _isBluetooth(gps.blocker)
        ? gps.blocker
        : _hasObd && !_skipObd && !obdLive && _isBluetooth(vehicle.blocker)
        ? vehicle.blocker
        : null;

    return PopScope(
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) return;
        _recorder.cancelPreparation();
        ref.read(gpsSourcePreferenceProvider.notifier).endSession();
      },
      child: RlScaffold(
        appBar: RlAppBar(title: strings.preflightTitle),
        body: Column(
          children: <Widget>[
            Expanded(
              child: RlPageWidth(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  children: <Widget>[
                    Text(
                      strings.preflightBody,
                      style: context.typography.bodyMedium?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    RlGroup(
                      children: <Widget>[
                        _SignalRow(
                          slot: gps,
                          title: strings.timerReadyGps,
                          status: _statusLine(
                            strings,
                            gps,
                            isLive: gpsLive,
                            isLate: _isLate,
                          ),
                          signal: gpsLive ? _Signal.live : _Signal.waiting,
                        ),
                        if (_hasObd)
                          _SignalRow(
                            slot: vehicle,
                            title: strings.obdTitle,
                            status: _skipObd && !obdLive
                                ? strings.preflightSkipped
                                : _statusLine(
                                    strings,
                                    vehicle,
                                    isLive: obdLive,
                                    isLate: _isLate,
                                  ),
                            signal: obdLive
                                ? _Signal.live
                                : _skipObd
                                ? _Signal.skipped
                                : _Signal.waiting,
                          ),
                      ],
                    ),
                    if (location != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.md),
                      RlNotice(
                        message: location == ReadyBlocker.locationService
                            ? strings.timerPhoneGpsNeedsService
                            : strings.timerPhoneGpsNeedsPermission,
                        actionLabel: location == ReadyBlocker.locationPermission
                            ? strings.timerPhoneGpsAllow
                            : strings.timerPhoneGpsSettings,
                        onAction: () => _clearLocation(location),
                      ),
                    ],
                    if (bluetooth != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.md),
                      RlNotice(
                        message: bluetooth == ReadyBlocker.bluetoothOff
                            ? strings.bluetoothOffSheetBody
                            : strings.bluetoothAccessSheetBody,
                        actionLabel: strings.preflightFixBluetooth,
                        onAction: () => ensureBluetoothReady(context, ref),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            _Actions(
              onUsePhone: gps.usesPhone || gpsLive ? null : _usePhone,
              onSkipObd: !_hasObd || _skipObd || obdLive ? null : _skip,
            ),
          ],
        ),
      ),
    );
  }

  static bool _isBluetooth(ReadyBlocker? blocker) => switch (blocker) {
    ReadyBlocker.bluetoothOff ||
    ReadyBlocker.bluetoothPermission ||
    ReadyBlocker.bluetoothSettings => true,
    _ => false,
  };

  static String _statusLine(
    AppStrings strings,
    ReadySlot slot, {
    required bool isLive,
    required bool isLate,
  }) {
    if (isLive) return strings.preflightReceiving;
    final String waitingCar = isLate
        ? strings.preflightCheckIgnition
        : strings.preflightWaitingCar;
    return switch (slot.state) {
      // Linked, and nothing has come through it.
      ReadySlotState.acquiring || ReadySlotState.ready =>
        slot.kind == ReadySlotKind.vehicle
            ? waitingCar
            : strings.timerReadyNoFix,
      // The recorder keeps trying a device it cannot reach.
      ReadySlotState.blocked
          when slot.blocker != ReadyBlocker.deviceUnreachable =>
        readySlotStatusLine(strings, slot)!,
      // Nothing was linked before Start, so one that is off is found out here.
      _ when isLate && slot.kind == ReadySlotKind.gps && !slot.usesPhone =>
        strings.preflightCheckGpsDevice,
      _ => strings.timerReadyConnecting,
    };
  }
}

enum _Signal { waiting, live, skipped }

/// One input: what covers it, what it is doing, and dots or a check.
class _SignalRow extends StatelessWidget {
  const _SignalRow({
    required this.slot,
    required this.title,
    required this.status,
    required this.signal,
  });

  final ReadySlot slot;
  final String title;
  final String status;
  final _Signal signal;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: <Widget>[
            Icon(readySlotIcon(slot.kind), size: 20, color: palette.inkMuted),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: context.typography.titleMedium),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '${readySlotTitle(context.strings, slot)} · $status',
                    style: context.typography.bodyMedium?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            switch (signal) {
              _Signal.waiting => const RlActivityDots(),
              _Signal.live => RlGlyph(
                RlGlyphs.check,
                size: 22,
                color: palette.linkUp,
              ),
              _Signal.skipped => const SizedBox.shrink(),
            },
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.onUsePhone, required this.onSkipObd});

  /// Null hides the button.
  final VoidCallback? onUsePhone;
  final VoidCallback? onSkipObd;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.sm,
          AppSpacing.page,
          AppSpacing.lg,
        ),
        child: RlPageWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (onUsePhone != null) ...<Widget>[
                RlButton(
                  label: strings.timerPhoneGpsConfirm,
                  onPressed: onUsePhone,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (onSkipObd != null) ...<Widget>[
                RlButton(
                  label: strings.preflightSkipObd,
                  variant: RlButtonVariant.secondary,
                  onPressed: onSkipObd,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              RlButton(
                label: strings.actionCancel,
                variant: RlButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
