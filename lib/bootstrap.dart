import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_config.dart';
import 'core/config/firebase_options.dart';
import 'core/storage/key_value_store.dart';
import 'core/storage/storage_providers.dart';
import 'services/analytics/analytics.dart';
import 'services/analytics/analytics_providers.dart';
import 'services/analytics/firebase/firebase_analytics_service.dart';
import 'services/analytics/usage_sharing_controller.dart';
import 'services/auth/auth_providers.dart';
import 'services/auth/firebase/firebase_auth_service.dart';
import 'services/diagnostics/app_log.dart';
import 'services/diagnostics/crash_reporter.dart';
import 'services/diagnostics/firebase/crashlytics_crash_reporter.dart';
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

  // First, so whatever goes wrong below is in the file too.
  final AppLog log = await AppLog.open();
  _startLogging(log);

  // Portrait-only outside of the (future) full-screen lap timer, which opts
  // into landscape itself.
  await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  final AppConfig config = AppConfig.fromEnvironment();
  final SharedPreferencesStore store = await SharedPreferencesStore.open();
  final bool firebaseReady = await _initializeFirebase(config);

  // Real drivers only: a build on a desk or in the nightly run would bury what
  // they report.
  final bool reports = config.isProduction && !kDebugMode;
  final (CrashReporter crashes, Analytics analytics) = firebaseReady
      ? await _startReporting(
          log,
          canReport: reports,
          allowed: store.getBool(UsageSharingController.storageKey) ?? false,
        )
      : (const NoCrashReporter(), const NoAnalytics());

  return <Override>[
    appLogProvider.overrideWithValue(log),
    appConfigProvider.overrideWithValue(config),
    keyValueStoreProvider.overrideWithValue(store),
    firebaseReadyProvider.overrideWithValue(firebaseReady),
    crashReporterProvider.overrideWithValue(crashes),
    analyticsProvider.overrideWithValue(analytics),
    canReportUsageProvider.overrideWithValue(firebaseReady && reports),
  ];
}

void _startLogging(AppLog log) {
  log.captureDebugPrint();
  debugPrint(
    'Orion: launched on ${Platform.operatingSystem} '
    '${Platform.operatingSystemVersion}',
  );

  // iOS suspends the app some moments after `paused`, and a suspended app
  // hears nothing from Bluetooth. Without these lines that gap in a recording
  // looks the same as a receiver that went quiet.
  AppLifecycleListener(
    onStateChange: (AppLifecycleState state) =>
        debugPrint('Orion: app ${state.name}'),
  );

  PlatformDispatcher.instance.onError = (Object error, StackTrace stackTrace) {
    debugPrint('Orion: uncaught error: $error\n$stackTrace');
    return false;
  };
}

/// Sends crashes and usage counts to Firebase, or makes sure it doesn't.
///
/// Neither is worth failing to open over.
Future<(CrashReporter, Analytics)> _startReporting(
  AppLog log, {
  required bool canReport,
  required bool allowed,
}) async {
  CrashReporter crashes = const NoCrashReporter();
  Analytics analytics = const NoAnalytics();
  try {
    crashes = await CrashlyticsCrashReporter.open(
      canReport: canReport,
      allowed: allowed,
    );
    analytics = await FirebaseAnalyticsService.open(
      canReport: canReport,
      allowed: allowed,
    );
  } catch (error) {
    debugPrint('Orion: could not start reporting: $error');
  }
  sendUncaughtErrors(crashes);
  log.mirror = crashes.log;
  return (crashes, analytics);
}

/// Adds [crashes] to whatever already hears about uncaught errors.
@visibleForTesting
void sendUncaughtErrors(CrashReporter crashes) {
  final FlutterExceptionHandler? onFlutterError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    onFlutterError?.call(details);
    // Silent ones are the framework's own, such as a picture that didn't load.
    if (!details.silent) crashes.reportFlutterError(details);
  };

  final ErrorCallback? onError = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (Object error, StackTrace stackTrace) {
    crashes.reportUncaught(error, stackTrace);
    return onError?.call(error, stackTrace) ?? false;
  };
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
