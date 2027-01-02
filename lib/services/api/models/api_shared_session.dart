import 'package:flutter/foundation.dart';

import 'api_driver.dart';
import 'api_session.dart';
import 'json.dart';

/// `model.SharedSession`: another driver's session.
@immutable
class ApiSharedSession {
  const ApiSharedSession({
    required this.id,
    required this.driver,
    this.trackConfigId,
    this.sessionType,
    this.status,
    this.startedAt,
    this.endedAt,
    this.summaryStatus,
    this.sharedWithYou = false,
    this.summary,
  });

  factory ApiSharedSession.fromJson(Map<String, Object?> json) =>
      ApiSharedSession(
        id: json.string('id'),
        driver: ApiDriver.fromJson(
          json.objectOrNull('driver') ?? const <String, Object?>{},
        ),
        trackConfigId: json.stringOrNull('track_config_id'),
        sessionType: SessionType.fromApi(json.stringOrNull('session_type')),
        status: SessionStatus.fromApi(json.stringOrNull('status')),
        startedAt: json.dateTimeOrNull('started_at'),
        endedAt: json.dateTimeOrNull('ended_at'),
        summaryStatus: SummaryStatus.fromApi(
          json.stringOrNull('summary_status'),
        ),
        sharedWithYou: json.boolean('shared_with_you'),
        summary: switch (json.objectOrNull('summary')) {
          final Map<String, Object?> brief => ApiSessionSummaryBrief.fromJson(
            brief,
          ),
          null => null,
        },
      );

  final String id;
  final ApiDriver driver;
  final String? trackConfigId;
  final SessionType? sessionType;
  final SessionStatus? status;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final SummaryStatus? summaryStatus;

  /// Shared with this driver by name, so they can take it off their own list.
  final bool sharedWithYou;

  final ApiSessionSummaryBrief? summary;
}

/// `model.SharedLayout`: the layout a shared session was driven on, which may
/// be one its driver made and nobody else has.
@immutable
class ApiSharedLayout {
  const ApiSharedLayout({
    required this.id,
    required this.trackId,
    required this.trackName,
    required this.name,
    this.lengthM,
    this.direction,
    this.startLine,
    this.splitLines,
    this.finishLine,
    this.corners,
    this.sampleDrivingLine,
  });

  factory ApiSharedLayout.fromJson(Map<String, Object?> json) =>
      ApiSharedLayout(
        id: json.string('id'),
        trackId: json.string('track_id'),
        trackName: json.string('track_name'),
        name: json.string('name'),
        lengthM: json.doubleOrNull('length_m'),
        direction: json.stringOrNull('direction'),
        startLine: json['start_line'],
        splitLines: json['split_lines'],
        finishLine: json['finish_line'],
        corners: json['corners'],
        sampleDrivingLine: json['sample_driving_line'],
      );

  final String id;
  final String trackId;
  final String trackName;
  final String name;
  final double? lengthM;
  final String? direction;

  // Geometry as sent, parsed by `TrackGeometry` when it is drawn.
  final Object? startLine;
  final Object? splitLines;
  final Object? finishLine;
  final Object? corners;
  final Object? sampleDrivingLine;
}

/// One page of other drivers' sessions, with each layout they were driven on.
@immutable
class ApiSharedSessionPage {
  const ApiSharedSessionPage({
    required this.sessions,
    this.layouts = const <ApiSharedLayout>[],
    this.totalCount = 0,
  });

  factory ApiSharedSessionPage.fromJson(Map<String, Object?> json) =>
      ApiSharedSessionPage(
        sessions: json.objectList('sessions', ApiSharedSession.fromJson),
        layouts: json.objectList('layouts', ApiSharedLayout.fromJson),
        totalCount: json.integerOrNull('total_count') ?? 0,
      );

  /// `GET /shared/sessions/{id}` carries one of each.
  factory ApiSharedSessionPage.fromSingle(Map<String, Object?> json) {
    final Map<String, Object?>? layout = json.objectOrNull('layout');
    final Map<String, Object?>? session = json.objectOrNull('session');
    if (session == null) throw const FormatException('Expected a session');
    return ApiSharedSessionPage(
      sessions: <ApiSharedSession>[ApiSharedSession.fromJson(session)],
      layouts: <ApiSharedLayout>[
        if (layout != null) ApiSharedLayout.fromJson(layout),
      ],
      totalCount: 1,
    );
  }

  final List<ApiSharedSession> sessions;
  final List<ApiSharedLayout> layouts;
  final int totalCount;
}
