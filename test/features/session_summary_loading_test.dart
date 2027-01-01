import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/application/saved_session_data.dart';
import 'package:orion/features/sessions/application/sessions_providers.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/tracks/application/tracks_providers.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/sessions_api.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/session_store.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/scored_session.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

/// Reads nothing from the phone until the test lets it.
class _HeldData extends SavedSessionData {
  _HeldData(super.store, super.api, this.gate);

  final Completer<void> gate;

  @override
  Stream<T> watch<T>(String ownerId, SavedPiece<T> piece) async* {
    await gate.future;
    yield* super.watch(ownerId, piece);
  }
}

/// What the page looks like between opening and having everything.
void main() {
  late Completer<void> gate;

  /// Opens the page the way the list does: with the sessions already read.
  Future<void> open(
    WidgetTester tester, {
    StoredSessionSummary? summary,
    ScriptedHttpService? http,
  }) async {
    // Tall enough to build every card at once, and wide because the test font
    // is, so that lines wrap no more than they do on a phone.
    tester.view
      ..physicalSize = const Size(800, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    gate = Completer<void>();
    final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          ...await ScoredSession.overrides(current: summary),
          if (http != null) httpServiceProvider.overrideWithValue(http),
          savedSessionDataProvider.overrideWith((Ref ref) {
            final SessionStore store = ref.watch(sessionStoreProvider);
            final SessionsApi api = ref.watch(sessionsApiProvider);
            return _HeldData(store, api, gate);
          }),
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: Consumer(
            builder: (_, WidgetRef ref, _) {
              ref
                ..watch(storedSessionsProvider)
                ..watch(storedTracksProvider);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => SessionSummaryScreen(sessionId: sessionId),
        ),
      ),
    );
    await tester.pump();
  }

  Map<String, double> tops(WidgetTester tester, List<String> texts) =>
      <String, double>{
        for (final String text in texts)
          text: tester.getTopLeft(find.text(text)).dy,
      };

  testWidgets('a saved session is on the page from its first frame', (
    WidgetTester tester,
  ) async {
    await open(tester);

    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    expect(find.text('Driver score'), findsOneWidget);
    expect(find.text('Laps'), findsOneWidget);
    expect(find.text('Time lost'), findsOneWidget);
  });

  testWidgets('nothing on the page moves as the graphs arrive', (
    WidgetTester tester,
  ) async {
    const List<String> held = <String>[
      'Summary',
      'Total time',
      'Top speed',
      'Driver score',
      'Laps',
      'Time lost',
    ];
    await open(tester);
    final Map<String, double> before = tops(tester, held);
    expect(find.text('Turns'), findsNothing);

    // A wait long enough to show the placeholders doesn't move it either.
    await tester.pumpAndSettle();
    expect(tops(tester, held), before);

    gate.complete();
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tops(tester, held), before);
    }
    await tester.pumpAndSettle();
    expect(tops(tester, held), before);
    expect(find.text('Turns'), findsOneWidget);
    expect(find.text('Best lap · Lap 9'), findsOneWidget);
  });

  testWidgets(
    'a session opened for the first time starts on the list figures',
    (WidgetTester tester) async {
      final ScriptedHttpService http = ScriptedHttpService(
        <Object?>[],
        routes: <String, Object?>{
          ...ScoredSession.routes,
          '/summary': summaryJson(
            overrides: <String, Object?>{'top_speed_mph': 74.0},
          ),
          '/samples': <String, Object?>{
            ...driveColumnsJson(),
            'lap_number': <int>[9, 9, 9, 9],
          },
        },
      )..gate = Completer<void>();
      await open(
        tester,
        summary: const StoredSessionSummary(
          bestLapMs: 88412,
          lapCount: 11,
          scoreOverall: 7.6,
          scoreConfidence: 0.9,
        ),
        http: http,
      );

      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      expect(find.text('1:28.41'), findsOneWidget);
      expect(find.text('76'), findsOneWidget);
      expect(find.text('Pace'), findsOneWidget);
      // Not read yet, which a dash would say was "no score".
      expect(find.text('—'), findsNothing);
      const List<String> held = <String>[
        '1:28.41',
        'Summary',
        'Top speed',
        'Driver score',
        'Laps',
      ];
      final Map<String, double> before = tops(tester, held);

      http.gate!.complete();
      gate.complete();
      await tester.pumpAndSettle();
      expect(tops(tester, held), before);
      expect(find.text('64'), findsOneWidget);
      expect(find.text('Summary'), findsOneWidget);
    },
  );
}
