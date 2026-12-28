import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/result/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../../widgets/rl_text_field.dart';
import '../../../auth/application/biometric_sign_in_controller.dart';
import '../../../auth/application/field_validators.dart';

/// Asks for the account's password, which the app never holds after sign-in,
/// and turns biometric sign-in on with it.
class BiometricPasswordSheet extends ConsumerStatefulWidget {
  const BiometricPasswordSheet({required this.title, super.key});

  /// Also the title of the system prompt on Android.
  final String title;

  @override
  ConsumerState<BiometricPasswordSheet> createState() =>
      _BiometricPasswordSheetState();
}

class _BiometricPasswordSheetState
    extends ConsumerState<BiometricPasswordSheet> {
  final TextEditingController _password = TextEditingController();
  String? _passwordError;
  AppFailure? _failure;
  bool _isBusy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isBusy) return;
    final String? error = FieldValidators.password(
      _password.text,
      context.strings,
    );
    setState(() {
      _passwordError = error;
      _failure = null;
      _isBusy = error == null;
    });
    if (error != null) return;

    final VoidResult result = await ref
        .read(biometricSignInControllerProvider.notifier)
        .enable(password: _password.text, prompt: widget.title);
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _isBusy = false;
      _failure = result.failureOrNull;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlSheet(
      title: widget.title,
      message: strings.settingsBiometricSheetBody,
      children: <Widget>[
        if (_failure != null) ...<Widget>[
          RlNotice(message: _failure!.describe(strings)),
          const SizedBox(height: AppSpacing.lg),
        ],
        RlTextField(
          label: strings.authPasswordLabel,
          hint: strings.authPasswordHint,
          controller: _password,
          errorText: _passwordError,
          obscurable: true,
          autofocus: true,
          enabled: !_isBusy,
          textInputAction: TextInputAction.done,
          autofillHints: const <String>[AutofillHints.password],
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: AppSpacing.xl),
        RlButton(
          label: strings.settingsBiometricConfirm,
          isBusy: _isBusy,
          onPressed: _submit,
        ),
      ],
    );
  }
}
