import 'dart:convert';
import 'dart:io';

import 'package:orion/core/config/app_config.dart';
import 'package:orion/services/api/api_endpoints.dart';

import 'live_server.dart';
import 'test_circuit.dart';

/// A driver's account, used to look at Perseus directly rather than through
/// the app: what the app says it uploaded is what is being checked.
class PerseusDriver {
  PerseusDriver._(this.email, this.token);

  static const String password = 'Orion-Test-9!';

  final String email;

  /// Their ID token.
  final String token;

  /// The layout [addTrack] made last.
  String? _layoutId;

  /// Makes a new account with a confirmed email.
  static Future<PerseusDriver> create(String name) async {
    final String email =
        '$name+${DateTime.now().microsecondsSinceEpoch}@example.com';
    await authEmulator.createAccount(email, password);
    final PerseusDriver driver = PerseusDriver._(
      email,
      await authEmulator.idToken(email, password),
    );
    // The first call is what gives an account its row in Perseus.
    await driver._send('GET', ApiEndpoints.currentUser);
    return driver;
  }

  /// Adds [circuit] to this driver's own tracks.
  Future<void> addTrack(String name, TestCircuit circuit) async {
    final Map<String, Object?> track =
        await _send('POST', ApiEndpoints.tracks, <String, Object?>{
              'name': name,
              'track_type': 'car',
              'types': <String>['car'],
              'center': <String, double>{
                'lat': circuit.centre.latitude,
                'lng': circuit.centre.longitude,
              },
            })
            as Map<String, Object?>;
    final Map<String, Object?> layout =
        await _send(
              'POST',
              ApiEndpoints.trackConfigs(track['id']! as String),
              circuit.layoutJson(),
            )
            as Map<String, Object?>;
    _layoutId = layout['id']! as String;
  }

  /// Fills in the profile, which is what makes a driver findable.
  Future<void> setProfile({
    required String username,
    required String firstName,
    required String lastName,
  }) => _send('POST', ApiEndpoints.profile, <String, Object?>{
    'username': username,
    'first_name': firstName,
    'last_name': lastName,
    'phone_number': '+15555550100',
    'city': 'Elko',
  });

  /// Uploads [drive] as a finished session at the layout [addTrack] made, and
  /// waits for its scores. Ten positions a second, the least that is scored.
  Future<String> addSession(TestDrive drive) async {
    final DateTime start = DateTime.now().toUtc().subtract(
      const Duration(hours: 1),
    );
    String at(Duration elapsed) => start.add(elapsed).toIso8601String();
    final List<Duration> lines = <Duration>[
      for (int lap = 1; lap <= drive.paces.length + 1; lap++)
        drive.startOfLap(lap),
    ];
    final Map<String, Object?> session =
        await _send('POST', ApiEndpoints.sessionBackfill, <String, Object?>{
              'session_type': 'circuit',
              'track_config_id': _layoutId,
              'started_at': at(Duration.zero),
              'ended_at': at(drive.duration),
              'laps': <Object?>[
                for (int lap = 0; lap <= lines.length; lap++)
                  <String, Object?>{
                    'lap_number': lap,
                    'started_at': at(lap == 0 ? Duration.zero : lines[lap - 1]),
                    // The last one never crosses the line.
                    if (lap < lines.length) ...<String, Object?>{
                      'ended_at': at(lines[lap]),
                      'duration_ms':
                          (lines[lap] -
                                  (lap == 0 ? Duration.zero : lines[lap - 1]))
                              .inMilliseconds,
                    },
                  },
              ],
              'samples': <Object?>[
                for (
                  Duration t = Duration.zero;
                  t < drive.duration;
                  t += const Duration(milliseconds: 100)
                )
                  _sample(
                    drive.carAt(t),
                    t,
                    at(t),
                    lines.where((Duration line) => line <= t).length,
                  ),
              ],
            })
            as Map<String, Object?>;
    final String id = session['id']! as String;
    for (int i = 0; i < 60; i++) {
      if (await summary(id) != null) return id;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    throw StateError('Perseus never scored session $id');
  }

  static Map<String, Object?> _sample(
    CarState car,
    Duration elapsed,
    String recordedAt,
    int lap,
  ) => <String, Object?>{
    'elapsed_s': elapsed.inMilliseconds / 1000 + 0.001,
    'lap_number': lap,
    'gps_update': true,
    'gps_delay_s': 0,
    'accuracy_m': 0.5,
    'lat': car.position.latitude,
    'lng': car.position.longitude,
    'altitude_m': 1500,
    'speed_mph': car.speedMps * 2.2369363,
    'heading': car.headingDegrees,
    'accel_x': car.longitudinalG,
    'accel_y': car.lateralG,
    'accel_z': 1,
    'recorded_at': recordedAt,
  };

  /// This driver's id, as other drivers' requests name them.
  Future<String> id() async =>
      (await _send('GET', ApiEndpoints.currentUser)
              as Map<String, Object?>)['id']!
          as String;

  Future<Map<String, Object?>> profileOf(String driverId) async =>
      await _send('GET', ApiEndpoints.driver(driverId)) as Map<String, Object?>;

  /// The sessions of another driver that this one can open.
  Future<List<Map<String, Object?>>> sessionsOf(String driverId) async => _rows(
    await _send('GET', ApiEndpoints.driverSessions(driverId)),
    'sessions',
  );

  Future<void> follow(String driverId) =>
      _send('PUT', ApiEndpoints.driverFollow(driverId));

  Future<void> acceptFollower(String driverId) =>
      _send('PUT', ApiEndpoints.myFollowRequest(driverId));

  Future<void> setSessionVisibility(String sessionId, String visibility) =>
      _send('PUT', ApiEndpoints.sessionVisibility(sessionId), <String, Object?>{
        'visibility': visibility,
      });

  Future<void> shareSession(String sessionId, String driverId) =>
      _send('PUT', ApiEndpoints.sessionShare(sessionId, driverId));

  Future<void> deleteAccount() async =>
      _send('DELETE', ApiEndpoints.user(await id()));

  /// What Perseus answers to [method] on [path], for the requests it must
  /// refuse.
  Future<int> statusOf(String method, String path, [Object? body]) async {
    final (int status, _) = await _request(method, path, body);
    return status;
  }

  Future<List<Map<String, Object?>>> sessions() async =>
      _rows(await _send('GET', ApiEndpoints.sessions), 'sessions');

  Future<List<Map<String, Object?>>> laps(String sessionId) async =>
      _rows(await _send('GET', ApiEndpoints.sessionLaps(sessionId)), 'laps');

  Future<List<Map<String, Object?>>> samples(String sessionId) async {
    final List<Map<String, Object?>> all = <Map<String, Object?>>[];
    while (true) {
      final List<Map<String, Object?>> page = _rows(
        await _send(
          'GET',
          '${ApiEndpoints.sessionSamples(sessionId)}'
              '?limit=1000&offset=${all.length}',
        ),
        'samples',
      );
      all.addAll(page);
      if (page.length < 1000) return all;
    }
  }

  Future<List<Map<String, Object?>>> devices() async =>
      _rows(await _send('GET', ApiEndpoints.devices), 'devices');

  /// The session's scores, or null while Perseus is still working them out.
  Future<Map<String, Object?>?> summary(String sessionId) async {
    final Map<String, Object?> body =
        await _send('GET', ApiEndpoints.sessionSummary(sessionId))
            as Map<String, Object?>;
    return body.containsKey('score_version') ? body : null;
  }

  static List<Map<String, Object?>> _rows(Object? body, String key) {
    final Object? rows = body is Map<String, Object?> ? body[key] : body;
    return (rows as List<Object?>? ?? const <Object?>[])
        .cast<Map<String, Object?>>();
  }

  Future<Object?> _send(String method, String path, [Object? body]) async {
    final (int status, String text) = await _request(method, path, body);
    if (status >= 300) throw StateError('$method $path: $status $text');
    return text.isEmpty ? null : jsonDecode(text);
  }

  Future<(int, String)> _request(
    String method,
    String path,
    Object? body,
  ) async {
    final HttpClient http = HttpClient();
    try {
      final HttpClientRequest request = await http.openUrl(
        method,
        Uri.parse('$liveApiBaseUrl$path'),
      );
      request.headers.set('Authorization', 'Bearer $token');
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final HttpClientResponse response = await request.close();
      return (
        response.statusCode,
        await response.transform(utf8.decoder).join(),
      );
    } finally {
      http.close();
    }
  }
}

/// Where the build under test expects Perseus.
String get liveApiBaseUrl => AppConfig.fromEnvironment().apiBaseUrl;
