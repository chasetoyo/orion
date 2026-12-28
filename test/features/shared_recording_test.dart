import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/lap_timer/application/lap_timer_state.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/sessions/application/session_import_controller.dart';
import 'package:orion/features/sessions/presentation/session_import_flow.dart';
import 'package:orion/features/sessions/presentation/widgets/shared_recording_listener.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/files/channel_shared_documents.dart';
import 'package:orion/services/files/document_picker.dart';
import 'package:orion/services/files/file_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_sheet.dart';

import '../support/fake_session_store.dart';
import '../support/fake_shared_documents.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';

class _Recorder extends SessionRecorder {
  _Recorder(this.phase);

  final LapTimerPhase phase;

  @override
  LapTimerState build() => LapTimerState(phase: phase);

  void become(LapTimerPhase phase) => state = LapTimerState(phase: phase);
}

Ok<PickedDocument?> _file(String name) =>
    Ok<PickedDocument?>(PickedDocument(name: name, bytes: Uint8List(3)));

const Map<String, Object?> _preview = <String, Object?>{
  'already_imported': false,
  'dry_run': true,
  'track': <String, Object?>{
    'outcome': 'matched',
    'track_name': 'High Plains Raceway',
  },
};

void main() {
  late FakeSharedDocuments shared;
  late _Recorder recorder;

  setUp(() => shared = FakeSharedDocuments());

  Future<ProviderContainer> open(
    WidgetTester tester, {
    LapTimerPhase phase = LapTimerPhase.idle,
  }) async {
    recorder = _Recorder(phase);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sharedDocumentsProvider.overrideWithValue(shared),
          sessionRecorderProvider.overrideWith(() => recorder),
          httpServiceProvider.overrideWithValue(
            ScriptedHttpService(<Object?>[_preview, _preview]),
          ),
          sessionStoreProvider.overrideWithValue(FakeSessionStore()),
          trackStoreProvider.overrideWithValue(FakeTrackStore()),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: SharedRecordingListener(
            child: Builder(
              builder: (BuildContext context) => GestureDetector(
                onTap: () => importSession(context),
                child: const Text('import'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.text('import')));
  }

  testWidgets('nothing shared, nothing opens', (WidgetTester tester) async {
    await open(tester);
    expect(find.byType(RlSheet), findsNothing);
  });

  testWidgets('a file that launched the app is checked', (
    WidgetTester tester,
  ) async {
    shared.waiting = _file('launch.vbo');
    await open(tester);

    expect(find.text('launch.vbo'), findsOneWidget);
    expect(find.text('High Plains Raceway'), findsOneWidget);
  });

  testWidgets('an open import sheet takes the shared file', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('import'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a file'), findsOneWidget);

    shared.share(_file('one.vbo'));
    await tester.pumpAndSettle();
    expect(find.text('one.vbo'), findsOneWidget);

    shared.share(_file('two.vbo'));
    await tester.pumpAndSettle();
    expect(find.text('one.vbo'), findsNothing);
    expect(find.text('two.vbo'), findsOneWidget);
    expect(find.byType(RlSheet, skipOffstage: false), findsOneWidget);
  });

  testWidgets('a file shared mid-session waits for the timer', (
    WidgetTester tester,
  ) async {
    await open(tester, phase: LapTimerPhase.running);
    shared.share(_file('day.vbo'));
    await tester.pumpAndSettle();
    expect(find.byType(RlSheet), findsNothing);

    recorder.become(LapTimerPhase.finished);
    await tester.pumpAndSettle();
    expect(find.byType(RlSheet), findsNothing);

    recorder.become(LapTimerPhase.idle);
    await tester.pumpAndSettle();
    expect(find.text('day.vbo'), findsOneWidget);
  });

  testWidgets('a file shared during an import waits for it to finish', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await open(tester);
    final StateController<bool> running = container.read(
      sessionImportRunningProvider.notifier,
    )..state = true;
    shared.share(_file('next.vbo'));
    await tester.pumpAndSettle();
    expect(find.byType(RlSheet), findsNothing);

    running.state = false;
    await tester.pumpAndSettle();
    expect(find.text('next.vbo'), findsOneWidget);
  });

  testWidgets('a file that is too big says so', (WidgetTester tester) async {
    shared.waiting = const Err<PickedDocument?>(
      SessionImportFailure(SessionImportFailureReason.tooLarge),
    );
    await open(tester);

    expect(find.textContaining('too big'), findsOneWidget);
    expect(find.text('Choose a file'), findsOneWidget);
  });

  group('the channel', () {
    const MethodChannel channel = MethodChannel('orion/shared_documents');

    Future<Result<PickedDocument?>> take(
      WidgetTester tester,
      Future<Object?> Function(MethodCall call) native,
    ) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        native,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final ChannelSharedDocuments documents = ChannelSharedDocuments();
      addTearDown(documents.dispose);
      return documents.take(maxBytes: 10);
    }

    testWidgets('hands over the file', (WidgetTester tester) async {
      final Result<PickedDocument?> result = await take(tester, (
        MethodCall call,
      ) async {
        expect(call.arguments, 10);
        return <String, Object?>{'name': 'a.csv', 'bytes': Uint8List(2)};
      });
      final PickedDocument? file = (result as Ok<PickedDocument?>).value;
      expect(file?.name, 'a.csv');
      expect(file?.bytes, hasLength(2));
    });

    testWidgets('tells too big from unreadable', (WidgetTester tester) async {
      for (final (String code, SessionImportFailureReason reason)
          in <(String, SessionImportFailureReason)>[
            ('too_large', SessionImportFailureReason.tooLarge),
            ('unopenable', SessionImportFailureReason.unopenable),
          ]) {
        final Result<PickedDocument?> result = await take(
          tester,
          (MethodCall call) async => throw PlatformException(code: code),
        );
        final AppFailure failure = (result as Err<PickedDocument?>).failure;
        expect((failure as SessionImportFailure).reason, reason);
      }
    });
  });
}
