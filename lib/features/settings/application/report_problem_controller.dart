import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/problem_reports_api.dart';
import '../../../services/app_info/app_info_providers.dart';
import '../../../services/app_info/app_info_service.dart';
import '../../../services/diagnostics/app_log.dart';

@immutable
class ReportProblemState {
  const ReportProblemState({
    this.isSending = false,
    this.failure,
    this.sent = false,
  });

  final bool isSending;
  final AppFailure? failure;

  /// Set once Perseus has the report.
  final bool sent;
}

/// Sends a driver's note, with the app's log, to Perseus.
class ReportProblemController extends AutoDisposeNotifier<ReportProblemState> {
  /// The last report tried. The same note keeps its id, so sending it again
  /// after a lost answer doesn't store it twice.
  ({String id, String message})? _tried;

  @override
  ReportProblemState build() => const ReportProblemState();

  void clearFailure() {
    if (state.failure != null) state = const ReportProblemState();
  }

  Future<void> send(String note) async {
    if (state.isSending) return;
    state = const ReportProblemState(isSending: true);

    final String message = note.trim();
    if (_tried?.message != message) {
      _tried = (id: _newUuid(), message: message);
    }

    // The driver may leave before a long log has gone out. It is sent anyway.
    final KeepAliveLink link = ref.keepAlive();
    try {
      final VoidResult result = await ref
          .read(problemReportsApiProvider)
          .send(
            ProblemReport(
              id: _tried!.id,
              message: message,
              appVersion: await _appVersion(),
              platform:
                  '${Platform.operatingSystem} '
                  '${Platform.operatingSystemVersion}',
              log: ref.read(appLogProvider).read(),
            ),
          );
      state = switch (result) {
        Ok<void>() => const ReportProblemState(sent: true),
        Err<void>(:final AppFailure failure) => ReportProblemState(
          failure: failure,
        ),
      };
    } finally {
      link.close();
    }
  }

  /// Not knowing the version is no reason to lose the report.
  Future<String> _appVersion() async {
    try {
      final AppInfo info = await ref.read(appInfoProvider.future);
      return '${info.version}+${info.buildNumber}';
    } catch (_) {
      return 'unknown';
    }
  }
}

/// A random (version 4) UUID, which is what Perseus takes as an id.
String _newUuid() {
  final Random random = Random.secure();
  final List<int> bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final String hex = bytes
      .map((int byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

final AutoDisposeNotifierProvider<ReportProblemController, ReportProblemState>
reportProblemControllerProvider =
    AutoDisposeNotifierProvider<ReportProblemController, ReportProblemState>(
      ReportProblemController.new,
      name: 'reportProblem',
    );
