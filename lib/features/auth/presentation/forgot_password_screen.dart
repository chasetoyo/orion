import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_text_field.dart';
import '../application/auth_form_controller.dart';
import '../application/field_validators.dart';
import '../application/resend_wait.dart';
import 'widgets/auth_layout.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({this.initialEmail, super.key});

  static Route<void> route({String? initialEmail}) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'forgot_password'),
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
        .read(authFormControllerProvider(AuthForm.passwordReset).notifier)
        .sendPasswordReset(email: _email.text);
  }

  void _clearErrors() {
    ref
        .read(authFormControllerProvider(AuthForm.passwordReset).notifier)
        .clearFailure();
    if (_emailError == null) return;
    setState(() => _emailError = null);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AuthFormState formState = ref.watch(
      authFormControllerProvider(AuthForm.passwordReset),
    );
    final String? sentTo = formState.passwordResetSentTo;

    return AuthLayout(
      isBusy: formState.isSubmitting,
      title: sentTo == null
          ? strings.authResetTitle
          : strings.authResetSentTitle,
      // The sent state says what happened, where the request state says what
      // will: the subtitle changes with it rather than repeating itself.
      subtitle: sentTo == null
          ? strings.authResetSubtitle
          : strings.authResetSentBody(sentTo),
      emphasis: sentTo,
      onBack: Navigator.of(context).pop,
      footer: sentTo == null
          ? RlButton(
              label: strings.authResetAction,
              isBusy: formState.isSubmitting,
              onPressed: _submit,
            )
          : _SentFooter(sentTo),
      children: <Widget>[
        if (formState.failure != null) ...<Widget>[
          RlNotice(message: formState.failure!.describe(strings)),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (sentTo == null)
          RlTextField(
            label: strings.authEmailLabel,
            hint: strings.authEmailHint,
            controller: _email,
            errorText: _emailError,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: emailAutofillHints,
            enabled: !formState.isSubmitting,
            autofocus: widget.initialEmail == null,
            onChanged: (_) => _clearErrors(),
            onSubmitted: (_) => _submit(),
          ),
      ],
    );
  }
}

class _SentFooter extends ConsumerWidget {
  const _SentFooter(this.sentTo);

  final String sentTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final Duration wait = ref.watch(
      resendWaitProvider(SentEmail(EmailKind.passwordReset, sentTo)),
    );
    return Column(
      children: <Widget>[
        RlButton(
          label: strings.authBackToSignInAction,
          onPressed: Navigator.of(context).pop,
        ),
        const SizedBox(height: AppSpacing.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: RlIconButton.extent),
          child: Center(
            heightFactor: 1,
            child: wait > Duration.zero
                ? Text(
                    strings.authResetResendWait(wait.inSeconds),
                    textAlign: TextAlign.center,
                    style: context.typography.bodyMedium,
                  )
                : AuthSwitchPrompt(
                    prompt: strings.authResetResendPrompt,
                    actionLabel: strings.authResetResendAction,
                    onTap: ref
                        .read(
                          authFormControllerProvider(
                            AuthForm.passwordReset,
                          ).notifier,
                        )
                        .resendPasswordReset,
                  ),
          ),
        ),
      ],
    );
  }
}
