import 'package:flutter/foundation.dart';

import '../../core/result/app_failure.dart';

/// Everything the app counts, in one list, so what leaves the phone can be read
/// in one place.
///
/// Values are kinds and counts. Never a name, an email, a place, a file name or
/// a lap time. Names stay as they are once shipped: a renamed event starts
/// again from zero.
@immutable
class AnalyticsEvent {
  const AnalyticsEvent._(
    this.name, [
    this.parameters = const <String, Object>{},
  ]);

  const AnalyticsEvent.signedUp() : this._('sign_up');

  const AnalyticsEvent.signedIn() : this._('login');

  AnalyticsEvent.sessionStarted({
    required String sessionType,
    required String gpsSource,
  }) : this._('session_started', <String, Object>{
         'session_type': sessionType,
         'gps_source': gpsSource,
       });

  AnalyticsEvent.sessionFinished({
    required String sessionType,
    required String gpsSource,
    required int laps,
    required Duration length,
    required bool hadObd,
  }) : this._('session_finished', <String, Object>{
         'session_type': sessionType,
         'gps_source': gpsSource,
         'laps': laps,
         'minutes': length.inMinutes,
         'had_obd': '$hadObd',
       });

  const AnalyticsEvent.sessionUploaded() : this._('session_uploaded');

  AnalyticsEvent.sessionUploadFailed(AppFailure failure)
    : this._('session_upload_failed', _reason(failure));

  const AnalyticsEvent.sessionImported() : this._('session_imported');

  AnalyticsEvent.sessionImportFailed(AppFailure failure)
    : this._('session_import_failed', _reason(failure));

  AnalyticsEvent.pictureShared({required String to})
    : this._('picture_shared', <String, Object>{'shared_to': to});

  AnalyticsEvent.devicePaired({required String type})
    : this._('device_paired', <String, Object>{'device_type': type});

  AnalyticsEvent.devicePairingFailed({
    required String type,
    required AppFailure failure,
  }) : this._('device_pairing_failed', <String, Object>{
         'device_type': type,
         ..._reason(failure),
       });

  const AnalyticsEvent.trackCreated() : this._('track_created');

  const AnalyticsEvent.layoutCreated() : this._('layout_created');

  final String name;
  final Map<String, Object> parameters;

  /// The kind of failure and never its text, which can quote the server or name
  /// a device.
  static Map<String, Object> _reason(AppFailure failure) => <String, Object>{
    'reason': '${failure.runtimeType}',
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnalyticsEvent &&
          other.name == name &&
          mapEquals(other.parameters, parameters);

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAllUnordered(parameters.keys),
    Object.hashAllUnordered(parameters.values),
  );

  @override
  String toString() => 'AnalyticsEvent($name, $parameters)';
}
