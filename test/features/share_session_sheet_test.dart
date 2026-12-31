import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/core/theme/share_picture_palette.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/sessions/presentation/share_session_sheet.dart';
import 'package:orion/features/sessions/presentation/widgets/share_picture.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/api/models/session_scoring.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_session.dart';
import 'package:orion/services/export/export_providers.dart';
import 'package:orion/services/export/picture_sharer.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_picture_sharer.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

void main() {
  late FakePictureSharer sharer;

  setUp(() => sharer = FakePictureSharer(apps: ShareApp.values));

  Future<void> open(
    WidgetTester tester,
    StoredSession session, {
    Object? trace,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionStoreProvider.overrideWithValue(
            FakeSessionStore(<StoredSession>[session]),
          ),
          trackStoreProvider.overrideWithValue(FakeTrackStore()),
          pictureSharerProvider.overrideWithValue(sharer),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(
              const <Object?>[],
              routes: <String, Object?>{'/trace': ?trace},
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: Builder(
            builder: (BuildContext context) => GestureDetector(
              onTap: () => ShareSessionSheet.show(context, session: session),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// Drawing the picture happens on the engine's side, outside fake time.
  Future<void> tapAndDraw(WidgetTester tester, String label) async {
    await tester.runAsync(() async {
      await tester.tap(find.text(label));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
  }

  Finder inPicture(SharePictureShape shape, String text) => find.descendant(
    of: find.byWidgetPredicate(
      (Widget w) => w is SharePicture && w.shape == shape,
    ),
    matching: find.textContaining(text),
  );

  StoredSession lapSession(StoredSessionSummary summary) => StoredSession(
    id: sessionId,
    userId: 'u',
    trackName: 'Summit Point',
    configName: 'Main',
    startedAt: DateTime(2026, 7, 20, 10),
    summary: summary,
  );

  const StoredSessionSummary newBest = StoredSessionSummary(
    isDetailed: true,
    bestLapMs: 88412,
    lapCount: 8,
    topSpeedMph: 118.4,
    avgSpeedMph: 68.2,
    scoreOverall: 7.6,
    paceReferenceMs: 89252,
    paceReferenceSource: PaceReferenceSource.personalBestVehicle,
  );

  final StoredSession drive = StoredSession(
    id: sessionId,
    userId: 'u',
    sessionType: SessionType.freeDrive,
    startedAt: DateTime(2026, 7, 20, 10),
    summary: const StoredSessionSummary(
      isDetailed: true,
      totalDistanceM: 61_477,
      durationMs: 3_840_000,
      avgSpeedMph: 41,
      topSpeedMph: 67,
    ),
  );

  testWidgets('a track session leads with its best lap and driver score', (
    WidgetTester tester,
  ) async {
    await open(tester, lapSession(newBest));

    for (final SharePictureShape shape in SharePictureShape.values) {
      for (final String text in <String>[
        'Summit Point',
        '20 Jul 2026 · Main',
        '1:28.41',
        '−0.84',
        'vs previous best',
        '118 mph',
        '76',
        'Driver score',
        'orion',
      ]) {
        expect(inPicture(shape, text), findsOneWidget, reason: text);
      }
    }
  });

  testWidgets('no gap is claimed without a best of this car to beat', (
    WidgetTester tester,
  ) async {
    for (final (int? reference, PaceReferenceSource source)
        in <(int?, PaceReferenceSource)>[
          (null, PaceReferenceSource.personalBestVehicle),
          (86_300, PaceReferenceSource.personalBestVehicle),
          (89_252, PaceReferenceSource.personalBestScaled),
        ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await open(
        tester,
        lapSession(
          StoredSessionSummary(
            bestLapMs: 88412,
            paceReferenceMs: reference,
            paceReferenceSource: source,
          ),
        ),
      );
      expect(
        inPicture(SharePictureShape.tall, 'vs previous best'),
        findsNothing,
      );
    }
  });

  testWidgets('sends the shape and background on show to the app tapped', (
    WidgetTester tester,
  ) async {
    await open(tester, lapSession(newBest));

    await tapAndDraw(tester, 'Instagram');
    expect(sharer.shared.single.app, ShareApp.instagram);
    expect(_sizeOf(sharer.shared.single.png), const Size(1080, 1920));

    await tester.drag(find.byType(PageView), const Offset(-250, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Blue background'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<SharePicture>(find.byType(SharePicture))
          .map((SharePicture p) => p.colors),
      everyElement(SharePicturePalette.blue),
    );

    await tapAndDraw(tester, 'More');
    expect(sharer.shared.last.app, isNull);
    expect(sharer.shared.last.title, '1:28.41 at Summit Point');
    expect(_sizeOf(sharer.shared.last.png), const Size(1080, 1080));
  });

  testWidgets('each preview frames its own picture exactly', (
    WidgetTester tester,
  ) async {
    await open(tester, lapSession(newBest));

    for (final SharePictureShape shape in SharePictureShape.values) {
      final Size frame = tester.getSize(
        find.ancestor(
          of: find.byWidgetPredicate(
            (Widget w) => w is SharePicture && w.shape == shape,
          ),
          matching: find.byType(FittedBox),
        ),
      );
      expect(frame.aspectRatio, moreOrLessEquals(shape.aspectRatio));
    }
  });

  testWidgets('offers only the apps the phone has', (
    WidgetTester tester,
  ) async {
    sharer = FakePictureSharer(apps: <ShareApp>[ShareApp.messages]);
    await open(tester, lapSession(newBest));

    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
    expect(find.text('Facebook'), findsNothing);
  });

  testWidgets('says so when the picture could not be shared', (
    WidgetTester tester,
  ) async {
    sharer.failure = const StorageFailure();
    await open(tester, lapSession(newBest));

    await tapAndDraw(tester, 'WhatsApp');
    expect(find.text("Couldn't share this picture."), findsOneWidget);
  });

  testWidgets('a free drive leads with distance and says its ends are off', (
    WidgetTester tester,
  ) async {
    final Map<String, Object?> trace = driveTraceJson();
    final List<Map<String, Object?>> points =
        trace['points']! as List<Map<String, Object?>>;
    for (int i = 0; i < points.length; i++) {
      points[i]['lat'] = 39.1 + i * 0.02;
    }
    await open(tester, drive, trace: trace);

    for (final String text in <String>[
      'Free drive',
      '38.2 mi',
      '1h 4m',
      '41 mph',
      '67 mph',
    ]) {
      expect(inPicture(SharePictureShape.tall, text), findsOneWidget);
    }
    expect(find.textContaining('Driver score'), findsNothing);
    expect(
      find.text('The start and end of your route are left off.'),
      findsOneWidget,
    );
  });

  testWidgets('a drive all within its hidden ends says there is no route', (
    WidgetTester tester,
  ) async {
    await open(tester, drive, trace: driveTraceJson());

    expect(
      find.text('This drive is too short to show its route.'),
      findsOneWidget,
    );
  });

  test('there is nothing to share before a best lap or a distance', () {
    expect(ShareSessionSheet.canShare(lapSession(newBest)), isTrue);
    expect(ShareSessionSheet.canShare(drive), isTrue);
    expect(
      ShareSessionSheet.canShare(lapSession(const StoredSessionSummary())),
      isFalse,
    );
    expect(
      ShareSessionSheet.canShare(
        const StoredSession(id: sessionId, userId: 'u'),
      ),
      isFalse,
    );
  });

  testWidgets('the summary menu opens it', (WidgetTester tester) async {
    final StoredSession session = lapSession(newBest);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionStoreProvider.overrideWithValue(
            FakeSessionStore(<StoredSession>[session]),
          ),
          trackStoreProvider.overrideWithValue(FakeTrackStore()),
          pictureSharerProvider.overrideWithValue(sharer),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(
              <Object?>[summaryComputingJson()],
              routes: <String, Object?>{
                '/opportunities': emptyOpportunitiesJson(),
              },
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: const SessionSummaryScreen(sessionId: sessionId),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();

    expect(find.byType(ShareSessionSheet), findsOneWidget);
  });
}

/// Width and height sit at a fixed place at the start of every PNG.
Size _sizeOf(Uint8List png) {
  final ByteData header = ByteData.sublistView(png, 16, 24);
  return Size(header.getUint32(0).toDouble(), header.getUint32(4).toDouble());
}
