import 'package:flutter/material.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_scaffold.dart';

/// A single lap's racing line, played back over the track map.
///
/// Scaffold only for now — the map, the racing line and the scrubber land in
/// the next change. Wired up now so `SessionSummaryScreen` has somewhere real
/// to push a tapped lap to.
class LapPlaybackScreen extends StatelessWidget {
  const LapPlaybackScreen({
    required this.sessionId,
    required this.lapNumber,
    super.key,
  });

  static Route<void> route({
    required String sessionId,
    required int lapNumber,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) =>
          LapPlaybackScreen(sessionId: sessionId, lapNumber: lapNumber),
    );
  }

  final String sessionId;
  final int lapNumber;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlScaffold(
      appBar: RlAppBar(title: strings.sessionsTitle, showBackButton: true),
      body: const SizedBox.shrink(),
    );
  }
}
