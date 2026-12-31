import 'dart:convert';
import 'dart:io';

import 'package:orion/core/config/firebase_options.dart';

/// The Firebase Auth emulator's out-of-band mailbox.
///
/// The emulator never sends mail; it records every verification and reset link
/// it *would* have sent. Reading them back lets a live test do what a person
/// does — open the emailed link — instead of flipping a flag on the account.
class AuthEmulator {
  AuthEmulator(this.host);

  /// "host:port", as in `FIREBASE_AUTH_EMULATOR_HOST`.
  final String host;

  String get _project => DefaultFirebaseOptions.currentPlatform.projectId;

  /// Links the emulator has recorded for [email], newest last.
  Future<List<EmulatorMail>> mailFor(
    String email, {
    required String requestType,
  }) async {
    final Map<String, Object?> body = await _getJson(
      '/emulator/v1/projects/$_project/oobCodes',
    );
    final List<Object?> codes =
        (body['oobCodes'] as List<Object?>?) ?? const <Object?>[];
    return <EmulatorMail>[
      for (final Map<String, Object?> c in codes.cast<Map<String, Object?>>())
        if (c['email'] == email && c['requestType'] == requestType)
          EmulatorMail(
            email: email,
            requestType: requestType,
            // The emulator advertises itself as 127.0.0.1; reach it the way
            // this device was told to.
            link: Uri.parse(
              c['oobLink']! as String,
            ).replace(host: host.split(':').first),
          ),
    ];
  }

  /// Opens the newest [requestType] link for [email], as tapping it would.
  Future<void> openLatestLink(
    String email, {
    required String requestType,
  }) async {
    final List<EmulatorMail> mail = await mailFor(
      email,
      requestType: requestType,
    );
    if (mail.isEmpty) {
      throw StateError('No $requestType email recorded for $email.');
    }
    final HttpClient http = HttpClient();
    try {
      final HttpClientRequest request = await http.getUrl(mail.last.link);
      final HttpClientResponse response = await request.close();
      await response.drain<void>();
    } finally {
      http.close();
    }
  }

  /// Makes an account whose email is already confirmed, or confirms the one
  /// that is there.
  Future<void> createAccount(String email, String password) async {
    final Map<String, Object?> existing = await _account(
      'accounts:lookup',
      <String, Object?>{
        'email': <String>[email],
      },
    );
    final List<Object?>? users = existing['users'] as List<Object?>?;
    if (users == null) {
      await _account('accounts', <String, Object?>{
        'email': email,
        'password': password,
        'emailVerified': true,
      });
      return;
    }
    await _account('accounts:update', <String, Object?>{
      'localId': (users.first! as Map<String, Object?>)['localId'],
      'emailVerified': true,
    });
  }

  /// Signs in without the app.
  Future<String> idToken(String email, String password) async {
    final Map<String, Object?> body = await _postJson(
      '/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword'
      '?key=${DefaultFirebaseOptions.android.apiKey}',
      <String, Object?>{
        'email': email,
        'password': password,
        'returnSecureToken': true,
      },
    );
    return body['idToken']! as String;
  }

  Future<Map<String, Object?>> _account(
    String call,
    Map<String, Object?> body,
  ) => _postJson(
    '/identitytoolkit.googleapis.com/v1/projects/$_project/$call',
    body,
  );

  Future<Map<String, Object?>> _postJson(
    String path,
    Map<String, Object?> body,
  ) async {
    final HttpClient http = HttpClient();
    try {
      final HttpClientRequest request = await http.postUrl(
        Uri.parse('http://$host$path'),
      );
      request.headers
        ..contentType = ContentType.json
        // What the emulator takes as the project's owner.
        ..set('Authorization', 'Bearer owner');
      request.write(jsonEncode(body));
      final HttpClientResponse response = await request.close();
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError('Auth emulator, $path: $text');
      }
      return jsonDecode(text) as Map<String, Object?>;
    } finally {
      http.close();
    }
  }

  Future<Map<String, Object?>> _getJson(String path) async {
    final HttpClient http = HttpClient();
    try {
      final HttpClientRequest request = await http.getUrl(
        Uri.parse('http://$host$path'),
      );
      final HttpClientResponse response = await request.close();
      final String text = await response.transform(utf8.decoder).join();
      return jsonDecode(text) as Map<String, Object?>;
    } finally {
      http.close();
    }
  }
}

class EmulatorMail {
  const EmulatorMail({
    required this.email,
    required this.requestType,
    required this.link,
  });

  final String email;
  final String requestType;
  final Uri link;
}
