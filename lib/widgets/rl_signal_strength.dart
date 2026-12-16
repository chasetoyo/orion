import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// Four small bars for a Bluetooth signal, [lit] of them on.
///
/// Smaller than [RlSignalBars], which is a hero readout for a GPS fix. This one
/// sits at the end of a list row, where a dBm figure alone asks a driver to
/// know what -71 means.
class RlSignalStrength extends StatelessWidget {
  const RlSignalStrength({required this.lit, this.semanticLabel, super.key});

  /// Maps an RSSI in dBm to bars. Thresholds are rule of thumb for BLE
  /// advertisers a few metres away, not a calibrated scale.
  factory RlSignalStrength.fromRssi(int rssi, {String? semanticLabel}) {
    final int lit = rssi >= -60
        ? 4
        : rssi >= -70
        ? 3
        : rssi >= -80
        ? 2
        : 1;
    return RlSignalStrength(lit: lit, semanticLabel: semanticLabel);
  }

  final int lit;
  final String? semanticLabel;

  static const List<double> _heights = <double>[6, 10, 14, 18];

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: SizedBox(
        height: _heights.last,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            for (final (int index, double height) in _heights.indexed) ...[
              if (index > 0) const SizedBox(width: AppSpacing.xs - 1),
              Container(
                width: 4,
                height: height,
                decoration: BoxDecoration(
                  color: index < lit ? palette.accent : palette.hairline,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.xs),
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
