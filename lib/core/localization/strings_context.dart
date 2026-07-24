import 'package:flutter/widgets.dart';

import '../../l10n/generated/app_strings.dart';

/// Shorthand for the generated translations.
///
/// Every user-visible string is looked up as `context.strings.<key>` and
/// defined in `lib/l10n/app_en.arb`. String literals never appear in widgets.
extension StringsContextX on BuildContext {
  AppStrings get strings => AppStrings.of(this);
}
