import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';

/// Whole-number gaps between a graph's lines, in milliseconds.
const List<int> _steps = <int>[
  100, 200, 500, 1000, 2000, 5000, 10000, 20000, 30000, 60000, 120000, //
  300000,
];

/// Round amounts of time lost from [leastMs] to [mostMs], nought among them
/// when it is in range. At most [lines].
List<int> lossTicks(double leastMs, double mostMs, {int lines = 4}) {
  final int step = _steps.firstWhere(
    (int s) => (mostMs - leastMs) / s < lines,
    orElse: () => _steps.last,
  );
  return <int>[
    for (int ms = (leastMs / step).ceil() * step; ms <= mostMs; ms += step) ms,
  ];
}

/// "0", "1s", "0.5s". A gain keeps its minus.
String lossTickLabel(AppStrings strings, int ms) {
  if (ms == 0) return '0';
  final String seconds = (ms.abs() / 1000).toStringAsFixed(
    ms % 1000 == 0 ? 0 : 1,
  );
  return strings.timeLostSeconds('${ms < 0 ? '−' : ''}$seconds');
}

/// The figures beside a graph: quiet, so the line stays the loudest thing.
TextStyle graphScaleStyle(BuildContext context) =>
    context.typography.labelSmall!.copyWith(
      fontSize: 12,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
      color: context.palette.inkMuted,
    );
