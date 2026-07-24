import 'package:flutter/material.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_empty_state.dart';

/// Track browser.
///
/// Placeholder for TRACK-04: lists `GET /api/v1/tracks` with search and the
/// custom-track entry point.
class TracksScreen extends StatelessWidget {
  const TracksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return RlEmptyState(
      icon: Icons.map_outlined,
      title: strings.tracksEmptyTitle,
      message: strings.tracksEmptyBody,
    );
  }
}
