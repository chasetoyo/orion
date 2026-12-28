import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/biometrics/biometric_credential_store.dart';
import '../../../services/biometrics/biometric_providers.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_text_field.dart';
import '../application/auth_form_controller.dart';
import '../application/biometric_sign_in_controller.dart';
import '../application/field_validators.dart';
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';
import 'widgets/auth_layout.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const SignInScreen());

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  final GlobalKey _emailKey = GlobalKey();
  final GlobalKey _passwordKey = GlobalKey();

  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppStrings strings = context.strings;
    final String? emailError = FieldValidators.email(_email.text, strings);
    final String? passwordError = FieldValidators.password(
      _password.text,
      strings,
    );
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
    });
    if (emailError != null || passwordError != null) {
      revealFieldError(emailError != null ? _emailKey : _passwordKey);
      return;
    }

    FocusScope.of(context).unfocus();
    await ref
        .read(authFormControllerProvider.notifier)
        .signIn(email: _email.text, password: _password.text);
  }

  Future<void> _submitWithBiometrics(String prompt) async {
    FocusScope.of(context).unfocus();
    await ref
        .read(authFormControllerProvider.notifier)
        .signInWithBiometrics(prompt: prompt);
  }

  void _clearErrors() {
    ref.read(authFormControllerProvider.notifier).clearFailure();
    if (_emailError == null && _passwordError == null) return;
    setState(() {
      _emailError = null;
      _passwordError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AuthFormState formState = ref.watch(authFormControllerProvider);
    // The phone is only asked what it can scan once something is saved.
    final BiometricKind? biometricKind =
        ref.watch(biometricSignInControllerProvider) == null
        ? null
        : ref.watch(biometricKindProvider).valueOrNull;
    final String? biometricLabel = biometricKind == null
        ? null
        : strings.authBiometricSignInAction(biometricKind.label(strings));

    return AuthLayout(
      title: strings.authSignInTitle,
      subtitle: strings.authSignInSubtitle,
      footer: AuthSwitchPrompt(
        prompt: strings.authNoAccountPrompt,
        actionLabel: strings.authSignUpAction,
        onTap: () => Navigator.of(context).push(SignUpScreen.route()),
      ),
      children: <Widget>[
        // Leads the form, where the answer to "did that work" is read first.
        if (formState.failure != null) ...<Widget>[
          RlNotice(message: formState.failure!.describe(strings)),
          const SizedBox(height: AppSpacing.lg),
        ],
        RlTextField(
          key: _emailKey,
          label: strings.authEmailLabel,
          hint: strings.authEmailHint,
          controller: _email,
          errorText: _emailError,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.username],
          enabled: !formState.isSubmitting,
          onChanged: (_) => _clearErrors(),
        ),
        const SizedBox(height: AppSpacing.lg),
        RlTextField(
          key: _passwordKey,
          label: strings.authPasswordLabel,
          hint: strings.authPasswordHint,
          controller: _password,
          errorText: _passwordError,
          obscurable: true,
          textInputAction: TextInputAction.done,
          autofillHints: const <String>[AutofillHints.password],
          enabled: !formState.isSubmitting,
          onChanged: (_) => _clearErrors(),
          onSubmitted: (_) => _submit(),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: RlButton(
              label: strings.authForgotPasswordAction,
              variant: RlButtonVariant.ghost,
              size: RlButtonSize.compact,
              expand: false,
              onPressed: () => Navigator.of(
                context,
              ).push(ForgotPasswordScreen.route(initialEmail: _email.text)),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        RlButton(
          label: strings.authSignInAction,
          isBusy: formState.isSubmitting,
          onPressed: _submit,
        ),
        if (biometricLabel != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlButton(
            label: biometricLabel,
            variant: RlButtonVariant.secondary,
            onPressed: formState.isSubmitting
                ? null
                : () => _submitWithBiometrics(biometricLabel),
          ),
        ],
      ],
    );
  }
}
