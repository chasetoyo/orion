import 'dart:convert';
import 'dart:io';

import 'package:orion/core/config/app_config.dart';
import 'package:orion/services/api/api_endpoints.dart';

import 'live_server.dart';
import 'test_circuit.dart';

/// A driver's account, used to look at Perseus directly rather than through
/// the app: what the app says it uploaded is what is being checked.
class PerseusDriver {
  PerseusDriver._(this.email, this._token);

  static const String password = 'Orion-Test-9!';

  final String email;
  final String _token;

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
    await _send(
      'POST',
      ApiEndpoints.trackConfigs(track['id']! as String),
      circuit.layoutJson(),
    );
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
    final HttpClient http = HttpClient();
    try {
      final HttpClientRequest request = await http.openUrl(
        method,
        Uri.parse('$liveApiBaseUrl$path'),
      );
      request.headers.set('Authorization', 'Bearer $_token');
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final HttpClientResponse response = await request.close();
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode >= 300) {
        throw StateError('$method $path: ${response.statusCode} $text');
      }
      return text.isEmpty ? null : jsonDecode(text);
    } finally {
      http.close();
    }
  }
}

/// Where the build under test expects Perseus.
String get liveApiBaseUrl => AppConfig.fromEnvironment().apiBaseUrl;
