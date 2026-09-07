import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/sessions_api.dart';
import 'session_insights_providers.dart';

/// What the examined lap is being measured against.
///
/// Modelled as one value rather than as a source plus a nullable lap number,
/// so it is impossible to hold "personal best, and also lap 4" — a state the
/// wire has no way to express and the sheet has no way to produce.
@immutable
sealed class DeltaReferenceChoice {
  const DeltaReferenceChoice();

  const factory DeltaReferenceChoice.lap(int lapNumber) = _LapChoice;

  /// The endpoint's own default. Chosen because the driver who just came off
  /// track wants their last lap against the quickest one they drove, and
  /// because it is the only reference that always exists in a session with
  /// two clean laps.
  static const DeltaReferenceChoice sessionBest = _SourceChoice(
    DeltaSource.sessionBest,
  );

  /// The comparison a single-session file browser structurally cannot make:
  /// the reference may live in a session driven months ago.
  static const DeltaReferenceChoice personalBest = _SourceChoice(
    DeltaSource.personalBest,
  );
}

@immutable
class _SourceChoice extends DeltaReferenceChoice {
  const _SourceChoice(this.source);

  final DeltaSource source;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _SourceChoice && other.source == source;

  @override
  int get hashCode => source.hashCode;
}

@immutable
class _LapChoice extends DeltaReferenceChoice {
  const _LapChoice(this.lapNumber);

  final int lapNumber;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _LapChoice && other.lapNumber == lapNumber;

  @override
  int get hashCode => lapNumber.hashCode;
}

/// The delta view's whole selection: which lap, against what.
@immutable
class DeltaSelection {
  const DeltaSelection({
    this.lapNumber,
    this.reference = DeltaReferenceChoice.sessionBest,
  });

  /// Null asks the server for the session's **last clean lap** — the driving
  /// that just happened.
  ///
  /// Deliberately not filled in client-side with the best lap. The best lap
  /// paired with the default reference compares a lap against itself and draws
  /// a flat line, which is precisely the trap the endpoint's defaults are
  /// chosen to avoid; the app does not get to reintroduce it.
  final int? lapNumber;

  final DeltaReferenceChoice reference;

  /// Whether this selection would compare a lap against itself.
  ///
  /// Only expressible once both sides are named — an unnamed lap resolves
  /// server-side, where the comparison is already guarded.
  bool get isSelfComparison => switch (reference) {
    _LapChoice(:final int lapNumber) => lapNumber == this.lapNumber,
    _ => false,
  };

  DeltaSelection withLap(int? lapNumber) =>
      DeltaSelection(lapNumber: lapNumber, reference: reference);

  DeltaSelection withReference(DeltaReferenceChoice reference) =>
      DeltaSelection(lapNumber: lapNumber, reference: reference);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeltaSelection &&
          other.lapNumber == lapNumber &&
          other.reference == reference;

  @override
  int get hashCode => Object.hash(lapNumber, reference);
}

/// The current selection for one session's comparison view.
///
/// Held apart from the fetch so changing the reference is one state write and
/// the request follows from it, rather than the screen sequencing two calls.
class DeltaSelectionController
    extends AutoDisposeFamilyNotifier<DeltaSelection, String> {
  @override
  DeltaSelection build(String arg) => const DeltaSelection();

  void setReference(DeltaReferenceChoice reference) {
    if (reference == state.reference) return;
    state = state.withReference(reference);
  }

  void setLap(int? lapNumber) {
    if (lapNumber == state.lapNumber) return;
    state = state.withLap(lapNumber);
  }
}

final AutoDisposeNotifierProviderFamily<
  DeltaSelectionController,
  DeltaSelection,
  String
>
deltaSelectionProvider = NotifierProvider.autoDispose
    .family<DeltaSelectionController, DeltaSelection, String>(
      DeltaSelectionController.new,
      name: 'deltaSelection',
    );

/// One session's delta trace, for the current selection.
///
/// **Checks the layout before it asks.** The delta endpoint is the single
/// feature in this group that fails rather than degrading — without a racing
/// line the samples have no distance and two laps cannot be aligned — and
/// Perseus flattens that 400 into the same opaque body as every other bad
/// request. The app already caches `sample_driving_line` for every layout, so
/// it answers the question locally, skips a request whose outcome it knows,
/// and gives the driver the sentence that actually explains the screen.
///
/// A layout the catalogue hasn't cached yet answers *unknown*, and the request
/// goes out: hiding a working feature from someone whose track list is merely
/// cold would be the worse mistake.
final AutoDisposeFutureProviderFamily<ApiSessionDelta, String>
sessionDeltaProvider = FutureProvider.autoDispose
    .family<ApiSessionDelta, String>((Ref ref, String sessionId) async {
      final bool? hasRacingLine = await ref.watch(
        sessionHasRacingLineProvider(sessionId).future,
      );
      if (hasRacingLine == false) {
        throw const AnalysisFailure(AnalysisFailureReason.noRacingLine);
      }

      final DeltaSelection selection = ref.watch(
        deltaSelectionProvider(sessionId),
      );

      final Result<ApiSessionDelta> result = await ref
          .watch(sessionsApiProvider)
          .delta(
            sessionId,
            lap: selection.lapNumber,
            reference: switch (selection.reference) {
              _SourceChoice(:final DeltaSource source) => source,
              _LapChoice() => null,
            },
            referenceLap: switch (selection.reference) {
              _LapChoice(:final int lapNumber) => lapNumber,
              _ => null,
            },
          );

      return switch (result) {
        Ok<ApiSessionDelta>(:final ApiSessionDelta value) => value,
        Err<ApiSessionDelta>(:final AppFailure failure) => throw failure,
      };
    }, name: 'sessionDelta');
