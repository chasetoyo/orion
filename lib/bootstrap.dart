import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_config.dart';
import 'core/config/firebase_options.dart';
import 'core/storage/key_value_store.dart';
import 'core/storage/storage_providers.dart';
import 'services/auth/auth_providers.dart';
import 'services/auth/firebase/firebase_auth_service.dart';
import 'services/http/http_providers.dart';

/// Prepares everything the widget tree assumes is already in place, then
/// returns the [ProviderScope] overrides to run the app with.
///
/// Startup must not fail because a placeholder hasn't been filled in: if
/// Firebase can't initialize, [firebaseReadyProvider] stays false and the auth
/// layer falls back to `UnconfiguredAuthService`, which surfaces a described
/// error on the sign-in screen instead of a crash on a black background.
Future<List<Override>> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Portrait-only outside of the (future) full-screen lap timer, which opts
  // into landscape itself.
  await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  final AppConfig config = AppConfig.fromEnvironment();
  final SharedPreferencesStore store = await SharedPreferencesStore.open();
  final bool firebaseReady = await _initializeFirebase(config);

  return <Override>[
    appConfigProvider.overrideWithValue(config),
    keyValueStoreProvider.overrideWithValue(store),
    firebaseReadyProvider.overrideWithValue(firebaseReady),
  ];
}

Future<bool> _initializeFirebase(AppConfig config) async {
  if (!DefaultFirebaseOptions.isConfigured) {
    debugPrint(
      'Orion: Firebase placeholders are unset — running without auth. '
      'Fill in lib/core/config/firebase_options.dart.',
    );
    return false;
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAuthService.useAuthEmulatorIfConfigured(
      config.firebaseAuthEmulatorHost,
    );
    return true;
  } catch (error, stackTrace) {
    debugPrint('Orion: Firebase failed to initialize: $error');
    debugPrintStack(stackTrace: stackTrace);
    return false;
  }
}
