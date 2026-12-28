import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/biometrics/biometric_credential_store.dart';
import '../../../services/biometrics/biometric_providers.dart';

/// Which account's password is saved behind the phone's biometrics, or null.
///
/// The account id sits in plain preferences because asking the secure store
/// would raise a prompt. It is an id rather than a flag so a second driver on
/// the same phone does not see the first one's setting as their own.
class BiometricSignInController extends Notifier<String?> {
  static const String storageKey = 'auth.biometric_user_id';

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  BiometricCredentialStore get _store =>
      ref.read(biometricCredentialStoreProvider);

  @override
  String? build() => _prefs.getString(storageKey);

  /// Checks [password] by signing in with it, then saves it. Saving it
  /// unchecked would only surface the typo after the driver had signed out.
  Future<VoidResult> enable({
    required String password,
    required String prompt,
  }) async {
    final String? email = ref.read(currentUserProvider)?.email;
    if (email == null) return const Err<void>(UnknownFailure());

    final Result<AuthUser> check = await ref
        .read(authServiceProvider)
        .signIn(email: email, password: password);
    switch (check) {
      case Err<AuthUser>(:final AppFailure failure):
        return Err<void>(failure);
      case Ok<AuthUser>(:final AuthUser value):
        final VoidResult saved = await _store.save(
          SavedCredentials(email: email, password: password),
          prompt: prompt,
        );
        if (saved.isErr) {
          // A save replaces, so whoever was saved before may be gone.
          await disable();
          return saved;
        }
        await _prefs.setString(storageKey, value.id);
        state = value.id;
        return saved;
    }
  }

  /// Deletes the saved password. On failure the setting stays on, because the
  /// password is still there.
  Future<VoidResult> disable() async {
    final VoidResult deleted = await _store.delete();
    if (deleted.isErr) return deleted;
    await _prefs.remove(storageKey);
    state = null;
    return deleted;
  }
}

final NotifierProvider<BiometricSignInController, String?>
biometricSignInControllerProvider =
    NotifierProvider<BiometricSignInController, String?>(
      BiometricSignInController.new,
      name: 'biometricSignIn',
    );

extension BiometricKindLabel on BiometricKind {
  String label(AppStrings strings) => switch (this) {
    BiometricKind.faceId => strings.biometricFaceId,
    BiometricKind.touchId => strings.biometricTouchId,
    BiometricKind.android => strings.biometricAndroid,
  };
}
