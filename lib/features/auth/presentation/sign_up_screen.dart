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

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'sign_up'),
    builder: (_) => const SignUpScreen(),
  );

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirmation = TextEditingController();

  final GlobalKey _emailKey = GlobalKey();
  final GlobalKey _passwordKey = GlobalKey();
  final GlobalKey _confirmationKey = GlobalKey();

  String? _emailError;
  String? _passwordError;
  String? _confirmationError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppStrings strings = context.strings;
    final String? emailError = FieldValidators.email(_email.text, strings);
    final String? passwordError = FieldValidators.password(
      _password.text,
      strings,
    );
    final String? confirmationError = FieldValidators.passwordConfirmation(
      _confirmation.text,
      _password.text,
      strings,
    );
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _confirmationError = confirmationError;
    });
    if (emailError != null ||
        passwordError != null ||
        confirmationError != null) {
      revealFieldError(
        emailError != null
            ? _emailKey
            : passwordError != null
            ? _passwordKey
            : _confirmationKey,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    await ref
        .read(authFormControllerProvider(AuthForm.signUp).notifier)
        .signUp(email: _email.text, password: _password.text);
  }

  void _clearErrors() {
    ref
        .read(authFormControllerProvider(AuthForm.signUp).notifier)
        .clearFailure();
    if (_emailError == null &&
        _passwordError == null &&
        _confirmationError == null) {
      return;
    }
    setState(() {
      _emailError = null;
      _passwordError = null;
      _confirmationError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AuthFormState formState = ref.watch(
      authFormControllerProvider(AuthForm.signUp),
    );

    return AuthLayout(
      isBusy: formState.isSubmitting,
      title: strings.authSignUpTitle,
      subtitle: strings.authSignUpSubtitle,
      onBack: Navigator.of(context).pop,
      footer: AuthSwitchPrompt(
        prompt: strings.authHasAccountPrompt,
        actionLabel: strings.authSignInAction,
        onTap: formState.isSubmitting ? null : Navigator.of(context).pop,
      ),
      children: <Widget>[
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
          autofillHints: emailAutofillHints,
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
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.newPassword],
          enabled: !formState.isSubmitting,
          onChanged: (_) => _clearErrors(),
        ),
        const SizedBox(height: AppSpacing.lg),
        RlTextField(
          key: _confirmationKey,
          label: strings.authConfirmPasswordLabel,
          controller: _confirmation,
          errorText: _confirmationError,
          obscurable: true,
          textInputAction: TextInputAction.done,
          autofillHints: const <String>[AutofillHints.newPassword],
          enabled: !formState.isSubmitting,
          onChanged: (_) => _clearErrors(),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: AppSpacing.xl),
        RlButton(
          label: strings.authSignUpAction,
          isBusy: formState.isSubmitting,
          onPressed: _submit,
        ),
      ],
    );
  }
}
