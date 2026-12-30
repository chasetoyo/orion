import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/scoring/score_band.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';

/// The words and figures on a shared picture.
@immutable
class SharePictureContent {
  const SharePictureContent({
    required this.title,
    required this.subtitle,
    required this.headline,
    required this.figures,
    required this.shareTitle,
    this.headlineLabel,
    this.gap,
  });

  /// Null when the session has nothing to lead a picture with: no best lap, or
  /// on a free drive no distance.
  static SharePictureContent? of(
    StoredSession session, {
    required String title,
    required UnitSystem units,
    required AppStrings strings,
  }) {
    final StoredSessionSummary? summary = session.summary;
    if (summary == null) return null;
    final DateTime? started = session.startedAt;
    final String? date = started == null
        ? null
        : DateFormatting.sessionDate(started.toLocal(), strings.localeName);
    final (String, String)? topSpeed = switch (summary.topSpeedMph) {
      final double mph => (
        Speed.fromMph(mph).label(units, strings),
        strings.sessionSummaryTopSpeed,
      ),
      null => null,
    };
    final (String, String)? avgSpeed = switch (summary.avgSpeedMph) {
      final double mph => (
        Speed.fromMph(mph).label(units, strings),
        strings.summaryAvgSpeed,
      ),
      null => null,
    };

    if (session.isFreeDrive) {
      final double? metres = summary.totalDistanceM;
      if (metres == null) return null;
      final String distance = _distance(metres, units, strings);
      final int? ms = summary.durationMs ?? _wallClockMs(session);
      return SharePictureContent(
        title: title,
        subtitle: date ?? '',
        headline: distance,
        figures: <(String, String)>[
          if (ms != null) (_duration(ms, strings), strings.freeDriveDuration),
          ?avgSpeed,
          ?topSpeed,
        ],
        shareTitle: strings.shareDriveTitle(distance),
      );
    }

    final LapTime? best = summary.bestLap;
    if (best == null) return null;
    final int? laps = summary.lapCount;
    final double? score = summary.scoreOverall;
    return SharePictureContent(
      title: title,
      subtitle: <String>[?date, ?session.configName].join(' · '),
      headlineLabel: strings.summaryBestLapTitle,
      headline: best.shortLabel,
      gap: _gap(summary, best),
      figures: <(String, String)>[
        if (laps != null) ('$laps', strings.sessionSummaryLapCount),
        ?topSpeed,
        // The server withholds a score it can't stand behind. A dash on a
        // picture would only look broken.
        if (score != null)
          ('${ScoreScale.shown(score)}', strings.summaryDriverScore)
        else
          ?avgSpeed,
      ],
      shareTitle: strings.shareLapTitle(best.shortLabel, title),
    );
  }

  /// The track, or "Free drive".
  final String title;
  final String subtitle;
  final String? headlineLabel;

  /// The best lap, or the distance driven.
  final String headline;

  /// How far under the previous best the best lap was.
  final String? gap;

  /// Up to three figures, each with its label.
  final List<(String value, String label)> figures;

  /// What the phone's share menu calls the picture.
  final String shareTitle;

  /// Null unless the previous best was beaten: a picture sent to friends is no
  /// place for how far off it a day was. Null too when the reference came from
  /// another car, which is an estimate and not a best anyone drove.
  static String? _gap(StoredSessionSummary summary, LapTime best) {
    final LapTime? reference = summary.paceReference;
    if (reference == null ||
        summary.paceReferenceSource == PaceReferenceSource.personalBestScaled ||
        best.differenceTo(reference) >= 0) {
      return null;
    }
    return best.deltaLabel(reference);
  }

  static String _distance(double metres, UnitSystem units, AppStrings strings) {
    final Distance distance = Distance.fromMetres(metres);
    final NumberFormat format = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 1,
    );
    return switch (units) {
      UnitSystem.imperial => strings.trackDistanceMiles(
        format.format(distance.miles),
      ),
      UnitSystem.metric => strings.trackDistanceKilometres(
        format.format(distance.kilometres),
      ),
    };
  }

  static int? _wallClockMs(StoredSession session) {
    final DateTime? start = session.startedAt;
    final DateTime? end = session.endedAt;
    if (start == null || end == null || end.isBefore(start)) return null;
    return end.difference(start).inMilliseconds;
  }

  /// "1h 4m", or "24m" under an hour.
  static String _duration(int milliseconds, AppStrings strings) {
    final int minutes = milliseconds ~/ Duration.millisecondsPerMinute;
    final int hours = minutes ~/ Duration.minutesPerHour;
    return hours == 0
        ? strings.profileMinutes(minutes)
        : strings.profileHoursMinutes(
            '$hours',
            minutes % Duration.minutesPerHour,
          );
  }
}
