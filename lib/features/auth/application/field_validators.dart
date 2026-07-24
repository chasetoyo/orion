import '../../../l10n/generated/app_strings.dart';

/// Client-side form checks.
///
/// They exist to spare a round trip, not to duplicate server rules — the
/// authoritative answer still comes back as an [AuthFailure]. Messages resolve
/// through [AppStrings] so validation copy stays in the ARB file.
abstract final class FieldValidators {
  static final RegExp _email = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  /// Minimum accepted password length. Firebase enforces six; we ask for eight.
  static const int minPasswordLength = 8;

  static String? email(String value, AppStrings strings) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) return strings.validationEmailRequired;
    if (!_email.hasMatch(trimmed)) return strings.validationEmailInvalid;
    return null;
  }

  static String? password(String value, AppStrings strings) {
    if (value.isEmpty) return strings.validationPasswordRequired;
    if (value.length < minPasswordLength) {
      return strings.validationPasswordTooShort;
    }
    return null;
  }

  static String? passwordConfirmation(
    String value,
    String original,
    AppStrings strings,
  ) {
    if (value != original) return strings.validationPasswordMismatch;
    return null;
  }
}
