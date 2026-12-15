import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_text_field.dart';
import '../application/auth_form_controller.dart';
import '../application/field_validators.dart';
import 'widgets/auth_layout.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({this.initialEmail, super.key});

  static Route<void> route({String? initialEmail}) {
    return MaterialPageRoute<void>(
      builder: (_) => ForgotPasswordScreen(initialEmail: initialEmail),
    );
  }

  /// Carried over from the sign-in form so the user doesn't retype it.
  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );

  String? _emailError;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppStrings strings = context.strings;
    final String? emailError = FieldValidators.email(_email.text, strings);
    setState(() => _emailError = emailError);
    if (emailError != null) return;

    FocusScope.of(context).unfocus();
    await ref
        .read(authFormControllerProvider.notifier)
        .sendPasswordReset(email: _email.text);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AuthFormState formState = ref.watch(authFormControllerProvider);
    final String? sentTo = formState.passwordResetSentTo;

    return AuthLayout(
      title: sentTo == null
          ? strings.authResetTitle
          : strings.authResetSentTitle,
      subtitle: strings.authResetSubtitle,
      onBack: Navigator.of(context).pop,
      children: <Widget>[
        if (sentTo != null) ...<Widget>[
          RlNotice(
            message: strings.authResetSentBody(sentTo),
            tone: RlNoticeTone.success,
          ),
          const SizedBox(height: AppSpacing.xl),
          RlButton(
            label: strings.actionDone,
            variant: RlButtonVariant.secondary,
            onPressed: Navigator.of(context).pop,
          ),
        ] else ...<Widget>[
          RlTextField(
            label: strings.authEmailLabel,
            hint: strings.authEmailHint,
            controller: _email,
            errorText: _emailError,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.username],
            enabled: !formState.isSubmitting,
            autofocus: widget.initialEmail == null,
            onChanged: (_) => setState(() => _emailError = null),
            onSubmitted: (_) => _submit(),
          ),
          if (formState.failure != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            RlNotice(message: formState.failure!.describe(strings)),
          ],
          const SizedBox(height: AppSpacing.xl),
          RlButton(
            label: strings.authResetAction,
            isBusy: formState.isSubmitting,
            onPressed: _submit,
          ),
        ],
      ],
    );
  }
}
