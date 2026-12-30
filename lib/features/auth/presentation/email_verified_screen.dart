import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_button.dart';
import '../application/just_verified_controller.dart';
import '../application/sign_out_controller.dart';
import 'widgets/auth_layout.dart';

/// Shown once, between verifying an email and the app.
class EmailVerifiedScreen extends ConsumerWidget {
  const EmailVerifiedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    return AuthLayout(
      title: strings.authVerifiedTitle,
      subtitle: strings.authVerifiedBody,
      footer: Column(
        children: <Widget>[
          RlButton(
            label: strings.authContinueAction,
            onPressed: ref.read(justVerifiedProvider.notifier).acknowledge,
          ),
          const SizedBox(height: AppSpacing.sm),
          RlButton(
            label: strings.authBackToSignInAction,
            variant: RlButtonVariant.ghost,
            size: RlButtonSize.compact,
            expand: false,
            onPressed: () =>
                ref.read(signOutControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      children: const <Widget>[],
    );
  }
}
