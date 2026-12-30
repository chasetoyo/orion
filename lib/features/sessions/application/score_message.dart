import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/scoring/score_band.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';
import 'sessions_providers.dart';

/// The words beside the driver score: what went well, never what didn't.
///
/// Two parts at most. The opener is the visit ("New best", "First visit") and
/// the strength is the best of Consistency, Control and Execution. Pace only
/// speaks through the opener: matching your own best scores 50, so read as a
/// score it would call a new best slow. Improvement carries no weight and is
/// never named.
abstract final class ScoreMessage {
  /// The lowest shown score that counts as a strength.
  static const int strengthFrom = 70;

  /// The lowest shown score that earns the stronger wording.
  static const int greatFrom = 85;

  /// Heaviest first, so a tie goes to the score that counts for more.
  static const List<SessionScore> _strengths = <SessionScore>[
    SessionScore.consistency,
    SessionScore.control,
    SessionScore.execution,
  ];

  /// Null when there is no overall score to stand beside. The reason it is
  /// missing belongs there instead.
  static String? headline(
    AppStrings strings,
    StoredSessionSummary summary, {
    required bool isFirstVisit,
  }) {
    if (summary.scoreOverall == null) return null;

    final String? strength = _strength(strings, summary);
    if (isNewBest(summary)) {
      return strength == null
          ? strings.scoreHeadlineNewBestOnly
          : strings.scoreHeadlineNewBest(strength);
    }
    if (isFirstVisit) {
      return strength == null
          ? strings.scoreHeadlineFirstVisitOnly
          : strings.scoreHeadlineFirstVisit(strength);
    }
    return strength == null
        ? strings.scoreHeadlineNothing
        : '${strength[0].toUpperCase()}${strength.substring(1)}';
  }

  /// Whether the best lap beat the driver's own previous best. One estimated
  /// from a different car was never driven, so beating it is not a record.
  static bool isNewBest(StoredSessionSummary summary) {
    final int? best = summary.bestLapMs;
    final int? previous = summary.paceReferenceMs;
    return best != null &&
        previous != null &&
        summary.paceReferenceSource ==
            PaceReferenceSource.personalBestVehicle &&
        best < previous;
  }

  static String? _strength(AppStrings strings, StoredSessionSummary summary) {
    final List<(SessionScore, int)> scored = <(SessionScore, int)>[
      for (final SessionScore score in _strengths)
        if (summary.score(score) case final double value)
          (score, ScoreScale.shown(value)),
    ];
    final List<(SessionScore, int)> strong = <(SessionScore, int)>[
      for (final (SessionScore, int) entry in scored)
        if (entry.$2 >= strengthFrom) entry,
    ];
    if (strong.isEmpty) return null;
    // One score on its own isn't all round.
    if (scored.length > 1 && strong.length == scored.length) {
      return strings.scoreStrengthAllRound;
    }

    final (SessionScore best, int shown) = strong.reduce(
      ((SessionScore, int) a, (SessionScore, int) b) => b.$2 > a.$2 ? b : a,
    );
    final bool great = shown >= greatFrom;
    return switch (best) {
      SessionScore.consistency =>
        great
            ? strings.scoreStrengthConsistencyGreat
            : strings.scoreStrengthConsistency,
      SessionScore.control =>
        great
            ? strings.scoreStrengthControlGreat
            : strings.scoreStrengthControl,
      _ =>
        great
            ? strings.scoreStrengthExecutionGreat
            : strings.scoreStrengthExecution,
    };
  }
}

/// Whether this session is the driver's first at its layout. False until the
/// stored sessions are read, and for a session with no layout.
final AutoDisposeProviderFamily<bool, String> isFirstVisitProvider = Provider
    .autoDispose
    .family<bool, String>((Ref ref, String sessionId) {
      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];
      StoredSession? session;
      for (final StoredSession s in sessions) {
        if (s.id == sessionId) session = s;
      }
      final String? layout = session?.trackConfigId;
      final DateTime? startedAt = session?.startedAt;
      if (layout == null || startedAt == null) return false;
      return !sessions.any(
        (StoredSession s) =>
            s.id != sessionId &&
            s.trackConfigId == layout &&
            (s.startedAt?.isBefore(startedAt) ?? false),
      );
    }, name: 'isFirstVisit');
