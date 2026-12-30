import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';

/// Whether the signed-in account's email was verified while the app was
/// watching, and the driver hasn't tapped Continue yet.
///
/// Only that moment counts: an account that was already verified when it signed
/// in goes straight to the app. `AuthGate` reads this and decides the screen.
class JustVerifiedController extends Notifier<bool> {
  @override
  bool build() {
    ref.listen<AsyncValue<AuthUser?>>(authStateProvider, (
      AsyncValue<AuthUser?>? previous,
      AsyncValue<AuthUser?> next,
    ) {
      final AuthUser? before = previous?.valueOrNull;
      final AuthUser? now = next.valueOrNull;
      if (now == null || (before != null && before.id != now.id)) {
        state = false;
      } else if (before != null &&
          !before.isEmailVerified &&
          now.isEmailVerified) {
        state = true;
      }
    });
    return false;
  }

  /// The Continue button.
  void acknowledge() => state = false;
}

final NotifierProvider<JustVerifiedController, bool> justVerifiedProvider =
    NotifierProvider<JustVerifiedController, bool>(
      JustVerifiedController.new,
      name: 'justVerified',
    );
