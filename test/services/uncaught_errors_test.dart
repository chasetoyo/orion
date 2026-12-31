import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/bootstrap.dart';

import '../support/fake_reporting.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('uncaught errors are reported and still reach the log', () {
    final FlutterExceptionHandler? flutterBefore = FlutterError.onError;
    final ErrorCallback? platformBefore = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = flutterBefore;
      PlatformDispatcher.instance.onError = platformBefore;
    });
    final List<Object> logged = <Object>[];
    FlutterError.onError = (FlutterErrorDetails d) => logged.add(d.exception);
    PlatformDispatcher.instance.onError = (Object error, StackTrace _) {
      logged.add(error);
      return false;
    };

    final FakeCrashReporter crashes = FakeCrashReporter();
    sendUncaughtErrors(crashes);
    FlutterError.onError!(const FlutterErrorDetails(exception: 'build'));
    FlutterError.onError!(
      const FlutterErrorDetails(exception: 'tile', silent: true),
    );
    final bool handled = PlatformDispatcher.instance.onError!(
      'async',
      StackTrace.empty,
    );

    expect(logged, <Object>['build', 'tile', 'async']);
    expect(crashes.uncaught, <Object>['build', 'async']);
    expect(handled, isFalse);
  });
}
