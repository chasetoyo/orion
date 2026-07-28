import '../../../l10n/generated/app_strings.dart';

/// The gender options offered.
///
/// The API takes a free-form string, so the wire values are fixed here and the
/// labels stay in the translation file. An unrecognised value coming back from
/// the server maps to null rather than being dropped silently on the next save
/// — see [Gender.fromApi].
enum Gender {
  male('male'),
  female('female'),
  other('other'),
  unspecified('unspecified');

  const Gender(this.apiValue);

  final String apiValue;

  static Gender? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final Gender gender in Gender.values) {
      if (gender.apiValue == normalized) return gender;
    }
    return null;
  }

  String label(AppStrings strings) => switch (this) {
    Gender.male => strings.profileGenderMale,
    Gender.female => strings.profileGenderFemale,
    Gender.other => strings.profileGenderOther,
    Gender.unspecified => strings.profileGenderUnspecified,
  };
}
