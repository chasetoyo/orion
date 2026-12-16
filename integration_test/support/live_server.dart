import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/app.dart';
import 'package:orion/bootstrap.dart';
import 'package:orion/core/config/firebase_options.dart';

import 'auth_emulator.dart';

/// Whether integration tests talk to the real Perseus server and Firebase Auth
/// emulator instead of fakes. Off by default.
///
/// ```sh
/// # mocked (default)
/// flutter test integration_test/screens_test.dart -d <device>
///
/// # live: Perseus + auth emulator from config/test.json
/// flutter test integration_test/screens_test.dart -d <device> \
///   --dart-define-from-file=config/test.json
/// ```
const bool useLiveServer = bool.fromEnvironment('LIVE_SERVER');
const String _testEmail = String.fromEnvironment('TEST_EMAIL');
const String _testPassword = String.fromEnvironment('TEST_PASSWORD');
const String _emulatorHost = String.fromEnvironment(
  'FIREBASE_AUTH_EMULATOR_HOST',
);

/// Pumps [OrionApp] and settles.
///
/// In mock mode the app runs with [mock] overrides (typically a signed-in
/// `FakeAuthService` and fake stores). In live mode it runs the real
/// `bootstrap()`, signs in as the test user against the auth emulator, and
/// uses real services (signed out instead when [signedIn] is false, for tests
/// that exercise the auth screens themselves); only [always] overrides (e.g. location, which a
/// simulator can't supply) still apply.
Future<void> pumpOrionApp(
  WidgetTester tester, {
  List<Override> mock = const <Override>[],
  List<Override> always = const <Override>[],
  bool signedIn = true,
}) async {
  final List<Override> overrides;
  if (useLiveServer) {
    _requireLiveConfig();
    overrides = <Override>[...await bootstrap(), ...always];
    if (signedIn) {
      await _signInTestUser();
    } else {
      // A session from an earlier run survives in the simulator's keychain.
      await FirebaseAuth.instance.signOut();
    }
  } else {
    overrides = <Override>[...mock, ...always];
  }
  await tester.pumpWidget(
    ProviderScope(overrides: overrides, child: const OrionApp()),
  );
  await tester.pumpAndSettle();
}

/// The auth emulator's mailbox. Only meaningful in live mode.
AuthEmulator get authEmulator => AuthEmulator(_emulatorHost);

/// Credentials of the seeded, already-verified test user.
const String liveTestEmail = _testEmail;
const String liveTestPassword = _testPassword;

void _requireLiveConfig() {
  if (_testEmail.isEmpty || _testPassword.isEmpty || _emulatorHost.isEmpty) {
    throw StateError(
      'LIVE_SERVER needs TEST_EMAIL, TEST_PASSWORD and '
      'FIREBASE_AUTH_EMULATOR_HOST. Pass --dart-define-from-file='
      'config/test.json (see config/test.json.example).',
    );
  }
}

/// Signs in as the test user, first marking its email verified on the
/// emulator, because `AuthGate` stops unverified users at `VerifyEmailScreen`.
Future<void> _signInTestUser() async {
  final FirebaseAuth auth = FirebaseAuth.instance;
  final UserCredential credential = await auth.signInWithEmailAndPassword(
    email: _testEmail,
    password: _testPassword,
  );
  if (credential.user!.emailVerified) return;

  final HttpClient http = HttpClient();
  try {
    final HttpClientRequest request = await http.postUrl(
      Uri.parse(
        'http://$_emulatorHost/identitytoolkit.googleapis.com/v1/projects/'
        '${DefaultFirebaseOptions.currentPlatform.projectId}/accounts:update',
      ),
    );
    request.headers
      ..contentType = ContentType.json
      ..set('Authorization', 'Bearer owner');
    request.write(
      jsonEncode(<String, Object?>{
        'localId': credential.user!.uid,
        'emailVerified': true,
      }),
    );
    final HttpClientResponse response = await request.close();
    await response.drain<void>();
  } finally {
    http.close();
  }
  await auth.currentUser!.reload();
  await auth.currentUser!.getIdToken(true);
}
