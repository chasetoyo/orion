import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/sessions/application/score_message.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/l10n/generated/app_strings_en.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';

import '../support/fake_session_store.dart';

void main() {
  /// Scores as shown, best lap against a previous best of 2:08.80.
  String? headline({
    double? consistency,
    double? control,
    double? execution,
    double? overall = 70,
    int bestMs = 129_500,
    int? previousMs = 128_800,
    PaceReferenceSource source = PaceReferenceSource.personalBestVehicle,
    bool firstVisit = false,
  }) => ScoreMessage.headline(
    AppStringsEn(),
    StoredSessionSummary(
      bestLapMs: bestMs,
      paceReferenceMs: previousMs,
      paceReferenceSource: previousMs == null ? null : source,
      scoreConsistency: consistency == null ? null : consistency / 10,
      scoreControl: control == null ? null : control / 10,
      scoreExecution: execution == null ? null : execution / 10,
      scoreOverall: overall == null ? null : overall / 10,
    ),
    isFirstVisit: firstVisit,
  );

  test('the rulebook examples read as written', () {
    expect(
      headline(consistency: 89, control: 70, execution: 68, bestMs: 127_960),
      'New best, very consistent',
    );
    expect(
      headline(consistency: 89, control: 72, execution: 75, bestMs: 128_800),
      'Strong all round',
    );
    expect(
      headline(consistency: 74, control: 71, execution: 60),
      'Consistent laps',
    );
    expect(
      headline(
        consistency: 89,
        control: 70,
        execution: 68,
        previousMs: null,
        firstVisit: true,
      ),
      'First visit, very consistent',
    );
    expect(
      headline(consistency: 48, control: 66, execution: 52, bestMs: 127_960),
      'New best lap',
    );
    expect(
      headline(consistency: 41, control: 62, execution: 55),
      'Time to find',
    );
  });

  test('a first visit with no strength still gets its opener', () {
    expect(
      headline(
        consistency: 41,
        control: 50,
        previousMs: null,
        firstVisit: true,
      ),
      'First visit done',
    );
  });

  test('a strength is judged on the rounded figure the driver sees', () {
    expect(headline(consistency: 69.5, control: 20), 'Consistent laps');
    expect(headline(consistency: 69.4, control: 20), 'Time to find');
    expect(headline(control: 84.6, consistency: 20), 'Great car control');
  });

  test('a tie goes to the score with more weight', () {
    expect(
      headline(consistency: 40, control: 80, execution: 80),
      'Good car control',
    );
  });

  test('one score on its own is not all round', () {
    expect(headline(consistency: 90), 'Very consistent');
    expect(headline(consistency: 90, control: 71), 'Strong all round');
  });

  test('a previous best estimated from another car is never beaten', () {
    expect(
      headline(
        consistency: 41,
        bestMs: 127_960,
        source: PaceReferenceSource.personalBestScaled,
      ),
      'Time to find',
    );
  });

  test('no overall score, no headline', () {
    expect(headline(consistency: 89, overall: null), isNull);
  });

  test('a first visit has no earlier session at the same layout', () async {
    StoredSession session(String id, int day, String? layout) => StoredSession(
      id: id,
      userId: 'u',
      trackConfigId: layout,
      startedAt: DateTime.utc(2026, 7, day),
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(
          FakeSessionStore(<StoredSession>[
            session('first', 1, 'a'),
            session('later', 2, 'a'),
            session('elsewhere', 3, 'b'),
            session('nowhere', 4, null),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(storedSessionsProvider, (_, _) {});
    await container.read(storedSessionsProvider.future);

    bool isFirst(String id) => container.read(isFirstVisitProvider(id));
    expect(isFirst('first'), isTrue);
    expect(isFirst('later'), isFalse);
    expect(isFirst('elsewhere'), isTrue);
    expect(isFirst('nowhere'), isFalse);
  });
}
