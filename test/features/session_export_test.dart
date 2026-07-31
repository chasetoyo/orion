import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/features/sessions/application/session_export_controller.dart';
import 'package:orion/services/export/export_providers.dart';
import 'package:orion/services/http/http_providers.dart';

import '../support/fake_file_exporter.dart';
import '../support/scripted_http_service.dart';

Map<String, Object?> _sampleJson(double elapsedS, {int lap = 0}) {
  return <String, Object?>{
    'id': 'sample-$elapsedS',
    'session_id': 'session-1',
    'elapsed_s': elapsedS,
    'lap_number': lap,
    'gps_update': true,
    'gps_delay_s': 0.0,
    'accuracy_m': 2.5,
    'lat': 39.73556,
    'lng': -103.8917433,
    'altitude_m': 1530.0,
    'speed_mph': 10.4,
    'heading': 210.8,
    'accel_x': 0.05,
    'accel_y': -0.04,
    'accel_z': -0.03,
    'obd_update': false,
  };
}

Map<String, Object?> _page(List<Map<String, Object?>> samples) =>
    <String, Object?>{'samples': samples};

Map<String, Object?> _lapJson(int number, int durationMs) => <String, Object?>{
  'id': 'lap-$number',
  'session_id': 'session-1',
  'lap_number': number,
  'duration_ms': durationMs,
};

({ProviderContainer container, FakeFileExporter exporter}) makeContainer(
  List<Object?> script,
) {
  final FakeFileExporter exporter = FakeFileExporter();
  final ProviderContainer container =
      ProviderContainer(
          overrides: <Override>[
            httpServiceProvider.overrideWithValue(ScriptedHttpService(script)),
            fileExporterProvider.overrideWithValue(exporter),
          ],
        )
        // Auto-dispose: a bare read lets the controller be torn down the moment
        // the test awaits, taking its state with it.
        ..listen<SessionExportState>(
          sessionExportControllerProvider('session-1'),
          (SessionExportState? previous, SessionExportState next) {},
        );
  addTearDown(container.dispose);
  return (container: container, exporter: exporter);
}

void main() {
  test('exports a session as a RaceRender file', () async {
    final result = makeContainer(<Object?>[
      _page(<Map<String, Object?>>[_sampleJson(0.1), _sampleJson(0.2)]),
      <Object?>[_lapJson(0, 163080)],
    ]);

    await result.container
        .read(sessionExportControllerProvider('session-1').notifier)
        .export(
          trackName: 'Barber Motorsports Park',
          startedAt: DateTime(2026, 7, 20, 9, 5),
        );

    final shared = result.exporter.shared.single;
    expect(shared.fileName, 'orion-barber-motorsports-park-20260720-0905.csv');
    expect(shared.contents, startsWith('# RaceRender Data\n'));
    expect(shared.contents, contains('Time,Lap,GPS_Update'));
    expect(
      result.container.read(sessionExportControllerProvider('session-1')),
      const SessionExportState(),
    );
  });

  test(
    'a failed sample page aborts rather than exporting a partial file',
    () async {
      // A data file with a hole in the middle is worse than no file: it opens
      // fine and quietly misrepresents the session.
      final result = makeContainer(<Object?>[const NetworkFailure()]);

      await result.container
          .read(sessionExportControllerProvider('session-1').notifier)
          .export();

      expect(result.exporter.shared, isEmpty);
      expect(
        result.container
            .read(sessionExportControllerProvider('session-1'))
            .failure,
        isA<NetworkFailure>(),
      );
    },
  );

  test('still exports when the laps request fails', () async {
    // Laps only add `# Lap` tags. Losing them costs precise lap timing, not
    // the file.
    final result = makeContainer(<Object?>[
      _page(<Map<String, Object?>>[_sampleJson(0.1)]),
      const ServerFailure(statusCode: 500),
    ]);

    await result.container
        .read(sessionExportControllerProvider('session-1').notifier)
        .export();

    expect(result.exporter.shared, hasLength(1));
    expect(result.exporter.shared.single.contents, isNot(contains('# Lap')));
    expect(
      result.container
          .read(sessionExportControllerProvider('session-1'))
          .failure,
      isNull,
    );
  });

  test('surfaces a share failure', () async {
    final result = makeContainer(<Object?>[
      _page(<Map<String, Object?>>[_sampleJson(0.1)]),
      <Object?>[],
    ]);
    result.exporter.failure = const StorageFailure();

    await result.container
        .read(sessionExportControllerProvider('session-1').notifier)
        .export();

    expect(
      result.container
          .read(sessionExportControllerProvider('session-1'))
          .failure,
      isA<StorageFailure>(),
    );
  });

  test('walks every page until one comes back short', () async {
    // The only signal the endpoint gives that the last page was reached.
    final ScriptedHttpService http = ScriptedHttpService(<Object?>[
      _page(<Map<String, Object?>>[
        for (int i = 0; i < 1000; i++) _sampleJson(i.toDouble()),
      ]),
      _page(<Map<String, Object?>>[_sampleJson(1000)]),
      <Object?>[],
    ]);
    final FakeFileExporter exporter = FakeFileExporter();
    final ProviderContainer container =
        ProviderContainer(
          overrides: <Override>[
            httpServiceProvider.overrideWithValue(http),
            fileExporterProvider.overrideWithValue(exporter),
          ],
        )..listen<SessionExportState>(
          sessionExportControllerProvider('session-1'),
          (SessionExportState? previous, SessionExportState next) {},
        );
    addTearDown(container.dispose);

    await container
        .read(sessionExportControllerProvider('session-1').notifier)
        .export();

    // Two sample pages plus the laps request.
    expect(http.paths, hasLength(3));
    final int rows = exporter.shared.single.contents
        .split('\n')
        .where((String line) => line.isNotEmpty && !line.startsWith('#'))
        .length;
    // 1001 samples plus the column header row.
    expect(rows, 1002);
  });
}
