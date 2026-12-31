import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'api_timeouts.dart';

/// A driver's note, with what the phone kept about the time it went wrong.
class ProblemReport {
  const ProblemReport({
    required this.id,
    required this.message,
    required this.appVersion,
    required this.platform,
    required this.log,
  });

  /// The longest note Perseus takes, in characters.
  static const int maxMessageLength = 2000;

  /// How much of the log goes, counted from its end. Perseus takes 4 MiB once
  /// unpacked, and JSON's escapes add to this.
  static const int maxLogLength = 2000000;

  /// A UUID made on the phone. Perseus keeps one report per id, so a retry
  /// after a lost answer doesn't add a second.
  final String id;
  final String message;
  final String appVersion;
  final String platform;
  final String log;

  Map<String, Object?> toJson() {
    // A crash can leave NUL bytes in the file, and Perseus refuses them.
    final String text = log.replaceAll('\u0000', '');
    return <String, Object?>{
      'id': id,
      'message': message,
      'app_version': appVersion,
      'platform': platform,
      'log': text.length > maxLogLength
          ? text.substring(text.length - maxLogLength)
          : text,
    };
  }
}

/// Typed access to the problem report endpoint.
class ProblemReportsApi {
  const ProblemReportsApi(this._http);

  final HttpService _http;

  /// `POST /api/v1/me/problem-reports`.
  Future<VoidResult> send(ProblemReport report) {
    return _http.post<void>(
      ApiEndpoints.myProblemReports,
      body: report.toJson(),
      gzipBody: true,
      timeout: ApiTimeouts.bulk,
      decode: Decode.nothing,
    );
  }
}

final Provider<ProblemReportsApi> problemReportsApiProvider =
    Provider<ProblemReportsApi>(
      (Ref ref) => ProblemReportsApi(ref.watch(httpServiceProvider)),
      name: 'problemReportsApi',
    );
