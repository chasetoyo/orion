import 'package:flutter/material.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_scaffold.dart';

/// Pick a track, arm the timer, drive.
///
/// Scaffold only for now — the track picker, permission flow and pending
/// uploads land in the next change. Wired into the shell now so the Timer tab
/// has somewhere real to point at.
class LapTimerScreen extends StatelessWidget {
  const LapTimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlScaffold(
      appBar: RlAppBar(title: strings.tabTimer),
      body: const SizedBox.shrink(),
    );
  }
}
