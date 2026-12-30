import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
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
      title: sentTo == null
          ? strings.authResetTitle
          : strings.authResetSentTitle,
      // The sent state says what happened, where the request state says what
      // will: the subtitle changes with it rather than repeating itself.
      subtitle: sentTo == null
          ? strings.authResetSubtitle
          : strings.authResetSentBody(sentTo),
      onBack: Navigator.of(context).pop,
      footer: sentTo == null
          ? null
          : RlButton(
              label: strings.authBackToSignInAction,
              onPressed: Navigator.of(context).pop,
            ),
      children: <Widget>[
        if (sentTo != null)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.xxl),
            child: Center(child: _SentBadge()),
          )
        else ...<Widget>[
          if (formState.failure != null) ...<Widget>[
            RlNotice(message: formState.failure!.describe(strings)),
            const SizedBox(height: AppSpacing.lg),
          ],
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
            onChanged: (_) => _clearErrors(),
            onSubmitted: (_) => _submit(),
          ),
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

/// The one piece of imagery on the sent state: a mail icon on a round tile.
class _SentBadge extends StatelessWidget {
  const _SentBadge();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(color: palette.surface, shape: BoxShape.circle),
      child: Icon(Icons.mail_outline_rounded, size: 32, color: palette.accent),
    );
  }
}
