import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/presentation/widgets/lap_quality_sheet.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_scoring.dart';

import '../support/session_fixtures.dart';

void main() {
  final AppStrings strings = lookupAppStrings(const Locale('en'));

  String bodyFor(String? code) {
    final ApiLap lap = ApiLap.fromJson(
      lapJson(
        id: 'l1',
        lapNumber: 1,
        quality: 'invalid',
        qualityReasonCode: code,
      ),
    );
    return LapQualityCopy.body(lap.quality, strings, reason: lap.invalidReason);
  }

  test('each reason code has its own words', () {
    final Set<String> bodies = <String>{
      for (final LapInvalidReason reason in LapInvalidReason.values)
        bodyFor(reason.apiValue),
    };
    expect(bodies, hasLength(LapInvalidReason.values.length));
    expect(bodies, isNot(contains(strings.lapQualityInvalidBody)));
  });

  test('no code, or an unknown one, reads as the general line', () {
    expect(bodyFor(null), strings.lapQualityInvalidBody);
    expect(bodyFor('something_newer'), strings.lapQualityInvalidBody);
  });
}
