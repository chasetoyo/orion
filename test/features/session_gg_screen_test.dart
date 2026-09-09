import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/session_gg_screen.dart';
import 'package:orion/features/sessions/presentation/widgets/gg_plot.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/session_analysis.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_session_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  Widget host(Object? ggResponse) {
    return ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(
          FakeSessionStore(<StoredSession>[storedSession(id: sessionId)]),
        ),
        httpServiceProvider.overrideWithValue(
          ScriptedHttpService(
            <Object?>[],
            routes: <String, Object?>{'/analysis/gg': ggResponse},
          ),
        ),
        keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: const SessionGgScreen(sessionId: sessionId),
      ),
    );
  }

  testWidgets('an aligned session reports its fit quality', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(ggJson()));
    await tester.pumpAndSettle();

    expect(find.byType(GgPlot), findsOneWidget);
    expect(find.text('Axes aligned to the car (78% fit).'), findsOneWidget);

    // The plot is square and takes the width, so the figures under it start
    // below the fold on a phone-sized viewport.
    await tester.scrollUntilVisible(find.text('Roundness'), 200);
    await tester.pumpAndSettle();

    // Roundness is the same 0-1 figure the Control score reads, so the picture
    // and the number cannot disagree.
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('1.18G'), findsOneWidget);
  });

  testWidgets('aligned: false says the axes are the phone\'s own', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(ggJson(aligned: false)));
    await tester.pumpAndSettle();

    // A driver reading a mounting angle as a driving flaw is worse served than
    // one shown nothing, so the caveat sits above the plot rather than under
    // it — and the plot is still drawn, because its size is still real.
    expect(
      find.textContaining("Axes are the phone's, not the car's"),
      findsOneWidget,
    );
    expect(
      find.textContaining('turned by however the phone was mounted'),
      findsOneWidget,
    );
    expect(find.byType(GgPlot), findsOneWidget);
    expect(find.textContaining('Axes aligned to the car'), findsNothing);
  });

  testWidgets('no usable friction circle is an empty state, not an error', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(<String, Object?>{
        'session_id': sessionId,
        'aligned': false,
        'peak_g': 0.0,
        'roundness': 0.0,
        'sectors': <Object?>[],
        'points': <Object?>[],
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('No cornering data'), findsOneWidget);
    expect(find.byType(GgPlot), findsNothing);
  });

  group('the G ladder', () {
    ApiSessionGg gg({required double peakG, required List<double> envelope}) {
      return ApiSessionGg.fromJson(<String, Object?>{
        'session_id': sessionId,
        'aligned': true,
        'peak_g': peakG,
        'roundness': 0.5,
        'sectors': <Map<String, Object?>>[
          for (int i = 0; i < envelope.length; i++)
            <String, Object?>{
              'angle_rad': i * 2 * math.pi / envelope.length,
              'envelope_g': envelope[i],
              'sample_count': 100,
            },
        ],
        'points': <Object?>[],
      });
    }

    test('the outermost ring clears the envelope, not the 95th percentile', () {
      // `peak_g` is p95, so an envelope drawn against it spills outside the
      // circle and the plot reads as broken rather than as fast.
      final List<double> rings = GgPlot.ringsFor(
        gg(peakG: 1.18, envelope: <double>[0.94, 1.02, 1.11, 1.42]),
      );

      expect(rings.last, greaterThanOrEqualTo(1.42));
    });

    test('the ladder is readable figures, and never more than a handful', () {
      for (final double peak in <double>[0.3, 0.8, 1.18, 2.4, 5.0]) {
        final List<double> rings = GgPlot.ringsFor(
          gg(peakG: peak, envelope: <double>[peak, peak, peak]),
        );

        expect(rings.length, inInclusiveRange(1, 4), reason: 'peak $peak');
        expect(rings.last, greaterThanOrEqualTo(peak), reason: 'peak $peak');
        // Evenly spaced off zero, so a driver can read a value off any ring.
        for (int i = 0; i < rings.length; i++) {
          expect(rings[i], closeTo(rings.first * (i + 1), 1e-9));
        }
      }
    });

    test('a session with no acceleration still gets a ladder', () {
      expect(GgPlot.ringsFor(gg(peakG: 0, envelope: <double>[])), isNotEmpty);
    });
  });
}
