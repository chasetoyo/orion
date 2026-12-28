import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/widgets/session_import_sheet.dart';
import 'package:orion/l10n/generated/app_strings.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/files/document_picker.dart';
import 'package:orion/services/files/file_providers.dart';
import 'package:orion/services/http/http_providers.dart';
import 'package:orion/widgets/rl_text_field.dart';

import '../support/fake_document_picker.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/scripted_http_service.dart';
import '../support/session_fixtures.dart';

Map<String, Object?> _result({
  required Map<String, Object?> track,
  bool alreadyImported = false,
  bool imported = false,
  String timeSource = 'utc',
}) => <String, Object?>{
  'already_imported': alreadyImported,
  'dry_run': !imported,
  if (imported) 'session': sessionJson(),
  'recording': <String, Object?>{
    'started_at': '2026-07-20T14:00:00Z',
    'duration_s': 1290.0,
    'time_source': timeSource,
  },
  'track': track,
};

const Map<String, Object?> _matched = <String, Object?>{
  'outcome': 'matched',
  'track_name': 'High Plains Raceway',
  'track_config_name': 'Full',
};

class _RecordingStore extends FakeSessionStore {
  _RecordingStore() : super(const []);

  final List<ApiSession> written = <ApiSession>[];

  @override
  Future<void> applyChanges(
    List<ApiSession> upserts,
    List<String> deletedIds,
  ) async => written.addAll(upserts);
}

class _Harness {
  _Harness(List<Object?> script)
    : http = ScriptedHttpService(
        script,
        // The syncs an import sets off, which these tests are not about.
        routes: <String, Object?>{
          '/sessions/changes': const NetworkFailure(),
          '/tracks': const NetworkFailure(),
        },
      );

  final ScriptedHttpService http;
  final _RecordingStore store = _RecordingStore();
  final FakeDocumentPicker picker = FakeDocumentPicker(
    PickedDocument(name: 'day.vbo', bytes: Uint8List(3)),
  );

  /// What the sheet returned.
  String? opened;

  Iterable<Map<String, Object?>> get imports => <Map<String, Object?>>[
    for (int i = 0; i < http.paths.length; i++)
      if (http.paths[i].endsWith('/import')) http.queries[i],
  ];

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          httpServiceProvider.overrideWithValue(http),
          sessionStoreProvider.overrideWithValue(store),
          trackStoreProvider.overrideWithValue(FakeTrackStore()),
          documentPickerProvider.overrideWithValue(picker),
          keyValueStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => GestureDetector(
                onTap: () async =>
                    opened = await showSessionImportSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('checks the file, then imports it on a second tap', (
    WidgetTester tester,
  ) async {
    final _Harness h = _Harness(<Object?>[
      _result(track: _matched),
      _result(track: _matched, imported: true),
    ]);
    await h.open(tester);
    await h.tap(tester, 'Choose a file');

    expect(find.text('day.vbo'), findsOneWidget);
    expect(find.text('High Plains Raceway'), findsOneWidget);
    expect(find.text('Full'), findsOneWidget);
    expect(find.text('22 min'), findsOneWidget);
    expect(find.byType(RlTextField), findsNothing);
    expect(h.imports.single, <String, Object?>{
      'filename': 'day.vbo',
      'dry_run': true,
    });
    expect(h.store.written, isEmpty);

    await h.tap(tester, 'Import');

    expect(h.imports.last, <String, Object?>{'filename': 'day.vbo'});
    expect(h.store.written.single.id, sessionId);
    expect(h.opened, sessionId);
  });

  testWidgets('a new track can be named', (WidgetTester tester) async {
    const Map<String, Object?> track = <String, Object?>{
      'outcome': 'new_track',
      'track_name': 'Imported track (39.1000, -77.9000)',
    };
    final _Harness h = _Harness(<Object?>[
      _result(track: track),
      _result(track: track, imported: true),
    ]);
    await h.open(tester);
    await h.tap(tester, 'Choose a file');
    expect(find.text('New track'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), ' Home Circuit ');
    await h.tap(tester, 'Import');

    expect(h.imports.last['track_name'], 'Home Circuit');
    expect(h.imports.last.containsKey('layout_name'), isFalse);
  });

  testWidgets('a recording with no laps is saved as a free drive', (
    WidgetTester tester,
  ) async {
    const Map<String, Object?> track = <String, Object?>{'outcome': 'none'};
    final _Harness h = _Harness(<Object?>[
      _result(track: track, timeSource: 'upload'),
      _result(track: track, imported: true),
    ]);
    await h.open(tester);
    await h.tap(tester, 'Choose a file');
    expect(find.text('Not in the file'), findsOneWidget);

    await h.tap(tester, 'Import');

    expect(h.imports.last['session_type'], 'free_drive');
  });

  testWidgets('a file imported before opens its session', (
    WidgetTester tester,
  ) async {
    final _Harness h = _Harness(<Object?>[
      _result(track: _matched, alreadyImported: true),
      _result(track: _matched, alreadyImported: true, imported: true),
    ]);
    await h.open(tester);
    await h.tap(tester, 'Choose a file');
    expect(find.text("You've already imported this file."), findsOneWidget);

    await h.tap(tester, 'Open session');

    expect(h.opened, sessionId);
  });

  testWidgets('an unreadable file asks for another', (
    WidgetTester tester,
  ) async {
    final _Harness h = _Harness(<Object?>[
      const ServerFailure(statusCode: 400),
      _result(track: _matched),
    ]);
    await h.open(tester);
    await h.tap(tester, 'Choose a file');
    expect(find.textContaining("Couldn't read that file"), findsOneWidget);
    expect(find.text('Try again'), findsNothing);

    await h.tap(tester, 'Choose a file');
    expect(find.text('Import'), findsOneWidget);
  });

  testWidgets('a dropped connection retries the same file', (
    WidgetTester tester,
  ) async {
    final _Harness h = _Harness(<Object?>[
      const NetworkFailure(),
      _result(track: _matched),
      const NetworkFailure(),
      _result(track: _matched, imported: true),
    ]);
    await h.open(tester);
    await h.tap(tester, 'Choose a file');
    await h.tap(tester, 'Try again');
    await h.tap(tester, 'Import');
    expect(find.textContaining('No connection'), findsOneWidget);
    expect(h.opened, isNull);

    await h.tap(tester, 'Import');
    expect(h.opened, sessionId);
  });

  testWidgets('backing out of the file browser changes nothing', (
    WidgetTester tester,
  ) async {
    final _Harness h = _Harness(<Object?>[]);
    h.picker.document = null;
    await h.open(tester);
    await h.tap(tester, 'Choose a file');

    expect(find.text('Choose a file'), findsOneWidget);
    expect(h.http.paths, isEmpty);
  });
}
