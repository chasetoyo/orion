import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../application/sessions_providers.dart';

/// What a compared lap is called: "Lap 4", with its day when another session
/// drove it.
typedef ComparedLap = ({String lap, String? date});

/// Names [other] as seen from the session [here].
ComparedLap watchComparedLap(
  WidgetRef ref,
  AppStrings strings, {
  required String here,
  required LapKey other,
}) {
  final DateTime? at = other.sessionId == here
      ? null
      : ref.watch(sessionByIdProvider(other.sessionId)).valueOrNull?.startedAt;
  return (
    lap: strings.sessionSummaryLapNumber(other.lapNumber),
    date: at == null
        ? null
        : DateFormatting.dayMonth(at.toLocal(), strings.localeName),
  );
}
