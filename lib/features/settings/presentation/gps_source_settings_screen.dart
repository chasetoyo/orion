import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/location/location_service.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_radio_mark.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../devices/application/device_navigation.dart';
import '../../devices/presentation/widgets/device_card.dart';
import '../../devices/presentation/widgets/device_link_pill.dart';
import '../../lap_timer/application/location_access.dart';
import '../../lap_timer/application/session_readiness.dart';
import '../../lap_timer/presentation/widgets/ready_tile.dart';
import '../application/units_controller.dart';

/// Where a session's GPS comes from, and whether that choice is a live one.
///
/// The two rows read what `ReadyTile` already reads off [SessionReadiness] —
/// the same tone, the same accuracy line — because this screen is where that
/// tile sends a driver, and the two should never disagree about what "ready"
/// looks like.
class GpsSourceSettingsScreen extends ConsumerWidget {
  const GpsSourceSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const GpsSourceSettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final GpsSourcePreference preference = ref.watch(
      gpsSourcePreferenceProvider,
    );
    final ReadySlot gps = ref.watch(sessionReadinessProvider).gps;

    return RlScaffold(
      appBar: RlAppBar(title: strings.gpsSourceTitle, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.lg,
          ),
          children: <Widget>[
            Text(
              strings.gpsSourceIntro,
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkFaint,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            _PhoneSourceCard(
              selected: preference == GpsSourcePreference.phone,
              gps: gps,
            ),
            const SizedBox(height: AppSpacing.md),
            _RaceBoxSourceCard(
              selected: preference == GpsSourcePreference.raceBox,
              gps: gps,
            ),
          ],
        ),
      ),
    );
  }
}

/// The shared shell: a hairline card that widens and tints its border once
/// selected. Rows inside are laid out by their own widgets — only the RaceBox
/// card needs a connecting ring or a Reconnect button beneath its row, and
/// threading that through a generic wrapper would cost more than it saves for
/// two call sites.
class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.borderColor,
    required this.selected,
    required this.child,
  });

  final Color borderColor;
  final bool selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceRaised,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
        border: Border.all(color: borderColor, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// The phone's own receiver: always selectable, and the one place location
/// permission is asked for as a direct result of a driver's choice rather than
/// discovered later on a blocked pre-flight tile.
class _PhoneSourceCard extends ConsumerWidget {
  const _PhoneSourceCard({required this.selected, required this.gps});

  final bool selected;
  final ReadySlot gps;

  Future<void> _select(WidgetRef ref) async {
    await ref
        .read(gpsSourcePreferenceProvider.notifier)
        .set(GpsSourcePreference.phone);

    final LocationService service = ref.read(locationServiceProvider);
    final LocationAvailability availability = await service.availability();
    if (availability.isRequestable) {
      await service.request();
    }
    ref.invalidate(locationAvailabilityProvider);
  }

  Future<void> _resolve(WidgetRef ref, ReadyBlocker blocker) async {
    await clearLocationBlock(ref.read(locationServiceProvider), blocker);
    ref.invalidate(locationAvailabilityProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    // Only meaningful once the phone is actually the active source — a
    // blocker on the RaceBox side has nothing to do with this row.
    final ReadyBlocker? blocker = selected ? gps.blocker : null;
    final String? quality = selected
        ? gpsQualityLine(strings, ref.watch(unitsProvider), gps)
        : null;

    return _SourceCard(
      borderColor: selected ? palette.accent : palette.hairline,
      selected: selected,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          RlListRow(
            label: strings.timerReadyPhoneGps,
            icon: Icons.smartphone_rounded,
            subtitle: quality,
            trailing: RlRadioMark(selected: selected),
            onTap: () => _select(ref),
          ),
          if (isLocationBlocker(blocker))
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: RlNotice(
                message: blocker == ReadyBlocker.locationService
                    ? strings.timerPhoneGpsNeedsService
                    : strings.timerPhoneGpsNeedsPermission,
                actionLabel: blocker == ReadyBlocker.locationPermission
                    ? strings.timerPhoneGpsAllow
                    : strings.timerPhoneGpsSettings,
                onAction: () => _resolve(ref, blocker!),
              ),
            ),
        ],
      ),
    );
  }
}

/// A paired RaceBox: greyed out and inert with nothing paired, otherwise
/// selectable, showing its own link state regardless of which source is
/// actually chosen — a driver on phone GPS with a RaceBox reconnecting in the
/// background should still be able to see that.
class _RaceBoxSourceCard extends ConsumerWidget {
  const _RaceBoxSourceCard({required this.selected, required this.gps});

  final bool selected;
  final ReadySlot gps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String? raceBoxId = ref.watch(pairedRaceBoxProvider);
    final bool paired = raceBoxId != null;
    final DeviceLinkState link = paired
        ? (ref.watch(deviceLinkStatesProvider).valueOrNull ??
                  const <String, DeviceLinkState>{})[raceBoxId] ??
              DeviceLinkState.disconnected
        : DeviceLinkState.disconnected;

    final String? quality = selected
        ? gpsQualityLine(strings, ref.watch(unitsProvider), gps)
        : null;

    // Working while the link itself is opening, or once it is up but this
    // screen's own readiness slot (only populated when RaceBox is the active
    // source) has not produced a fix yet.
    final bool working =
        paired &&
        (link == DeviceLinkState.connecting ||
            (selected && gps.state == ReadySlotState.acquiring));

    final Color borderColor = !paired
        ? palette.hairline
        : switch (link) {
            DeviceLinkState.connected => palette.linkUp,
            DeviceLinkState.connecting => palette.linkPending,
            DeviceLinkState.disconnected => palette.linkDown,
          };

    final Widget card = _SourceCard(
      borderColor: borderColor,
      selected: selected,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          RlListRow(
            label: DeviceCard.typeLabel(strings, ApiDeviceType.raceBoxMini),
            icon: Icons.satellite_alt_rounded,
            subtitle: paired ? quality : strings.gpsSourceRaceBoxNotPaired,
            tone: paired ? null : palette.inkFaint,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (paired) ...<Widget>[
                  DeviceLinkPill(state: link),
                  const SizedBox(width: AppSpacing.sm),
                ],
                RlRadioMark(selected: selected),
              ],
            ),
            onTap: paired
                ? () => ref
                      .read(gpsSourcePreferenceProvider.notifier)
                      .set(GpsSourcePreference.raceBox)
                : null,
          ),
          if (paired && link == DeviceLinkState.disconnected)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: RlButton(
                label: strings.gpsSourceReconnectAction,
                variant: RlButtonVariant.secondary,
                size: RlButtonSize.compact,
                expand: false,
                onPressed: () =>
                    openPairedDeviceDetail(context, ref, raceBoxId),
              ),
            ),
        ],
      ),
    );

    return working ? _ConnectingRing(color: borderColor, child: card) : card;
  }
}

/// A bright arc, sweeping continuously around the card it wraps.
///
/// A rotating highlight rather than the breathing pulse `ReadyTile` and
/// `DeviceLinkPill` already use elsewhere: this card can sit in a "working"
/// state for the length of a full discovery scan, and the request behind it
/// specifically wanted the effect to read as "actively trying", not as one
/// more thing quietly blinking.
class _ConnectingRing extends StatefulWidget {
  const _ConnectingRing({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  State<_ConnectingRing> createState() => _ConnectingRingState();
}

class _ConnectingRingState extends State<_ConnectingRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;

    return Stack(
      children: <Widget>[
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? _) => CustomPaint(
                painter: _ConnectingRingPainter(
                  angle: _controller.value * 2 * math.pi,
                  color: widget.color,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConnectingRingPainter extends CustomPainter {
  const _ConnectingRingPainter({required this.angle, required this.color});

  final double angle;
  final Color color;

  static const double _strokeWidth = 2.5;
  static const double _arc = math.pi / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    // Inset by half the stroke so the arc paints on top of the card's own
    // border rather than bleeding past its rounded corners.
    final RRect rrect = RRect.fromRectAndRadius(
      bounds.deflate(_strokeWidth / 2),
      const Radius.circular(AppRadii.lg),
    );

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..shader = SweepGradient(
        colors: <Color>[
          color.withValues(alpha: 0),
          color,
          color.withValues(alpha: 0),
        ],
        stops: const <double>[0, 0.5, 1],
        endAngle: _arc,
        transform: GradientRotation(angle),
      ).createShader(bounds);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _ConnectingRingPainter oldDelegate) =>
      oldDelegate.angle != angle || oldDelegate.color != color;
}
