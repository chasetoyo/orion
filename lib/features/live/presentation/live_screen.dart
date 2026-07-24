import 'package:flutter/material.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_empty_state.dart';

/// Live track map.
///
/// Placeholder for LIVE-06/07: subscribes to `raceline/{trackId}/cars/+` on
/// EMQX and renders opted-in drivers.
class LiveScreen extends StatelessWidget {
  const LiveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return RlEmptyState(
      icon: Icons.podcasts_outlined,
      title: strings.liveEmptyTitle,
      message: strings.liveEmptyBody,
    );
  }
}
