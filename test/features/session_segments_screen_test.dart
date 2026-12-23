import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/session_segments_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/opportunities_section.dart';
import 'package:orion/features/sessions/presentation/widgets/segment_matrix.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  Widget host({required Object? opportunities, Object? segments}) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(
          FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]),
        ),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{
              '/opportunities': opportunities,
              '/segments': segments,
            },
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const SessionSegmentsScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('the full ranking leads, in seconds', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(opportunities: opportunitiesJson(), segments: segmentsJson()),
    );
    await tester.pumpAndSettle();

    // A segment is a stretch of track, and the only thing to say about a
    // stretch is how long it took — the mirror of the corner ranking, which is
    // in mph because a corner is a thing you do.
    expect(find.text('0.42s available'), findsOneWidget);
    expect(find.text('0.21s available'), findsOneWidget);
    expect(find.text('1:26.940'), findsOneWidget); // theoretical best
    expect(find.byType(SegmentMatrix), findsOneWidget);
  });

  testWidgets('a lap missing a segment shows no lap time', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> segments = segmentsJson();
    (segments['segments']! as List<Map<String, Object?>>).removeWhere(
      (Map<String, Object?> s) =>
          s['lap_number'] == 7 && s['segment_index'] == 1,
    );
    await tester.pumpWidget(
      host(opportunities: opportunitiesJson(), segments: segments),
    );
    await tester.pumpAndSettle();

    // The sum of what is left is not a lap time.
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('an empty ranking reads as a property of the track', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(opportunities: emptyOpportunitiesJson(), segments: segmentsJson()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not available at this track'), findsOneWidget);
    expect(
      find.textContaining('No splits or corners recorded'),
      findsOneWidget,
    );
    // Not a failure state: nothing here suggests retrying or waiting.
    expect(find.text('Something went wrong'), findsNothing);
    expect(find.byType(SegmentMatrix), findsNothing);
  });

  testWidgets('a derived segmentation still ranks, without a footnote', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> derived = opportunitiesJson()
      ..['segment_source'] = 'corners';

    await tester.pumpWidget(
      host(opportunities: derived, segments: segmentsJson()),
    );
    await tester.pumpAndSettle();

    // The ranking still draws; there is no footnote about where it came from.
    expect(find.textContaining('Segments follow the corners'), findsNothing);
    expect(find.byType(OpportunityRow), findsWidgets);
  });

  testWidgets('the ranking still shows when the matrix has not arrived', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        opportunities: opportunitiesJson(),
        segments: <String, Object?>{
          'session_id': sessionId,
          'segment_count': 0,
          'segments': <Object?>[],
        },
      ),
    );
    await tester.pumpAndSettle();

    // The matrix is supporting detail; the ranking already answers "where".
    expect(find.text('0.42s available'), findsOneWidget);
    expect(find.byType(SegmentMatrix), findsNothing);
  });
}
