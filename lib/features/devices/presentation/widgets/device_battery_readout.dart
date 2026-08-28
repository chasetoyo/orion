import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/bluetooth/device_battery.dart';

/// How much charge a device has left: a gauge that fills, and the number.
///
/// The gauge is painted rather than picked from the icon set because Material's
/// battery glyphs quantise to six steps, so 34% and 49% draw identically — and
/// the whole point of showing this is the distance between "fine" and "find a
/// cable". A drawn bar also takes its colours from the palette in both themes.
///
/// The colour is the reading, at a glance: green while there is a track day's
/// worth left, amber once it wants a cable before the next session, red once it
/// wants one now. On a cable it is the accent with a bolt beside it, because a
/// charging device is not a state to be warned about.
///
/// With no reading it draws an empty, faint gauge and says nothing. A percentage
/// from a link that has since dropped is a lie the driver would act on, and a
/// dash where the number was is louder than the missing number deserves — the
/// outline alone keeps the card's shape while admitting it knows nothing.
class DeviceBatteryReadout extends StatelessWidget {
  const DeviceBatteryReadout({
    required this.battery,
    this.compact = false,
    super.key,
  });

  /// Null when the device is not reporting — nothing is paired, or the link is
  /// down. The gauge stays, greyed and empty; the figure goes.
  final DeviceBattery? battery;

  /// Drops the "Battery" label, for the list card where the row above already
  /// says which device this is and space is the scarcer thing.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final DeviceBattery? battery = this.battery;

    if (battery == null) {
      return Semantics(
        label: strings.devicesBatteryLabel,
        child: _BatteryGauge(percent: 0, tone: palette.inkFaint),
      );
    }

    // Charging outranks the rest: a device on a cable is being dealt with, and
    // warning about it would train a driver to ignore the colour.
    final Color tone = battery.isCharging
        ? palette.accent
        : battery.isCritical
        ? palette.chargeCritical
        : battery.isLow
        ? palette.warning
        : palette.linkUp;

    final String value = strings.devicesBatteryPercent(battery.percent);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _BatteryGauge(percent: battery.percent, tone: tone),
        // A bolt, not a word. "Charging" beside a percentage doubles the width
        // of a readout that lives in a card's corner, and the state it reports
        // is the one a driver needs least — the number is already going up.
        if (battery.isCharging) ...<Widget>[
          const SizedBox(width: AppSpacing.xxs),
          Icon(Icons.bolt_rounded, size: 14, color: tone),
        ],
        SizedBox(width: battery.isCharging ? AppSpacing.xs : AppSpacing.sm),
        Text(
          compact ? value : '${strings.devicesBatteryLabel} · $value',
          style: context.typography.bodySmall?.copyWith(color: tone),
        ),
      ],
    );
  }
}

class _BatteryGauge extends StatelessWidget {
  const _BatteryGauge({required this.percent, required this.tone});

  final int percent;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(22, 11),
      painter: _BatteryGaugePainter(
        percent: percent,
        tone: tone,
        track: context.palette.hairline,
      ),
    );
  }
}

class _BatteryGaugePainter extends CustomPainter {
  const _BatteryGaugePainter({
    required this.percent,
    required this.tone,
    required this.track,
  });

  final int percent;
  final Color tone;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const double capWidth = 2;
    const double capInset = 1.5;
    final double bodyWidth = size.width - capWidth - capInset;
    final Rect body = Rect.fromLTWH(0, 0, bodyWidth, size.height);
    const Radius radius = Radius.circular(2.5);

    canvas.drawRRect(
      RRect.fromRectAndRadius(body.deflate(0.5), radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = track,
    );

    // The terminal, so the shape reads as a battery at 11pt tall rather than
    // as a progress bar.
    final RRect terminal = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        bodyWidth + capInset,
        size.height * 0.3,
        capWidth,
        size.height * 0.4,
      ),
      const Radius.circular(1),
    );
    canvas.drawRRect(terminal, Paint()..color = track);

    // A floor on the fill: a device at 2% still has to draw something, and a
    // sliver a fraction of a pixel wide reads as empty — which is the one
    // state this must never be confused with, since empty means "no reading".
    final double fraction = (percent.clamp(0, 100)) / 100;
    final double inner = bodyWidth - 4;
    final double filled = fraction == 0
        ? 0
        : (inner * fraction).clamp(2, inner);
    if (filled <= 0) return;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(2, 2, filled, size.height - 4),
        const Radius.circular(1),
      ),
      Paint()..color = tone,
    );
  }

  @override
  bool shouldRepaint(_BatteryGaugePainter oldDelegate) =>
      oldDelegate.percent != percent ||
      oldDelegate.tone != tone ||
      oldDelegate.track != track;
}
