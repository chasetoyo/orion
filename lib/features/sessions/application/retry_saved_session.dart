import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'saved_session_data.dart';
import 'session_insights_providers.dart';
import 'sessions_providers.dart';

/// Asks again for whatever a session's screen could not load, and completes
/// when the answers are in. An answer that fails again is the screen's to show,
/// so nothing is thrown from here.
///
/// The screens show figures worked out from several answers, so the one to ask
/// for again is a level below the provider that reported the error.
Future<void> retrySavedSession(WidgetRef ref, String sessionId) async {
  ref.read(savedSessionDataFor(sessionId)).forgetFailures(sessionId);

  final List<Future<Object?>> answers = <Future<Object?>>[];
  void retry<T>(AutoDisposeStreamProvider<T> provider) {
    if (!ref.exists(provider) || !ref.read(provider).hasError) return;
    ref.invalidate(provider);
    answers.add(ref.read(provider.future));
  }

  retry(sessionLapsProvider(sessionId));
  retry(sessionTelemetryProvider(sessionId));
  retry(sessionSegmentsProvider(sessionId));
  retry(sessionCornersProvider(sessionId));
  for (final Future<Object?> answer in answers) {
    try {
      await answer;
    } on Object catch (error) {
      debugPrint('Orion: retry failed: $error');
    }
  }
}
