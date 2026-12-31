import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/analytics/usage_sharing_controller.dart';
import '../../../widgets/rl_button.dart';
import '../../auth/presentation/widgets/auth_layout.dart';

/// Asks, once per phone, whether the app may report how it is used. Shows
/// [child] once there is an answer.
///
/// Part of the first route rather than one of its own, so it can't be swiped
/// away unanswered or unwound by `AuthGate`.
class UsageConsentGate extends ConsumerWidget {
  const UsageConsentGate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool asking =
        ref.watch(canReportUsageProvider) &&
        ref.watch(usageSharingProvider) == null;
    return AnimatedSwitcher(
      duration: AppDurations.standard,
      child: asking ? const _UsageConsentScreen() : child,
    );
  }
}

class _UsageConsentScreen extends ConsumerWidget {
  const _UsageConsentScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UsageSharingController sharing = ref.read(
      usageSharingProvider.notifier,
    );
    return AuthLayout(
      title: strings.usageConsentTitle,
      subtitle: strings.usageConsentBody,
      footer: Column(
        children: <Widget>[
          RlButton(
            label: strings.usageConsentAllow,
            onPressed: () => sharing.set(enabled: true),
          ),
          const SizedBox(height: AppSpacing.md),
          RlButton(
            label: strings.usageConsentDecline,
            variant: RlButtonVariant.secondary,
            onPressed: () => sharing.set(enabled: false),
          ),
        ],
      ),
      children: const <Widget>[],
    );
  }
}
