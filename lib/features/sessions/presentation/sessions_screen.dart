import 'package:flutter/material.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_empty_state.dart';

/// Session history.
///
/// Placeholder for ANALYSIS-01/02: lists `GET /api/v1/sessions` and opens lap
/// analysis.
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return RlEmptyState(
      icon: Icons.timer_outlined,
      title: strings.sessionsEmptyTitle,
      message: strings.sessionsEmptyBody,
    );
  }
}
