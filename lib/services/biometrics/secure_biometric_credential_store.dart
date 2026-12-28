import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import 'biometric_credential_store.dart';

/// Keychain on iOS, Keystore-encrypted preferences on Android.
///
/// The OS enforces the scan when the value is decrypted. `local_auth` is only
/// asked what is enrolled, never whether to let someone in.
class SecureBiometricCredentialStore implements BiometricCredentialStore {
  const SecureBiometricCredentialStore();

  static const String _key = 'credentials';

  static const IOSOptions _ios = IOSOptions(
    accountName: 'orion_biometric_sign_in',
    accessibility: KeychainAccessibility.unlocked_this_device,
    accessControlFlags: <AccessControlFlag>[
      AccessControlFlag.biometryCurrentSet,
    ],
  );

  FlutterSecureStorage _storage({String? prompt}) => FlutterSecureStorage(
    iOptions: _ios,
    aOptions: AndroidOptions.biometric(
      enforceBiometrics: true,
      // Off, the first scan unlocks the store until the process dies.
      requireBiometricsPerOperation: true,
      // biometricType stays off strongBiometricOnly: the plugin ignores that prompt's Cancel
      // button, so the call never returns. The cost is that the phone's PIN
      // is accepted too.
      storageNamespace: 'orion_biometric_sign_in',
      biometricPromptTitle: prompt,
      biometricPromptSubtitle: '',
    ),
  );

  @override
  Future<BiometricKind?> availableKind() async {
    try {
      final List<BiometricType> enrolled = await LocalAuthentication()
          .getAvailableBiometrics();
      if (enrolled.contains(BiometricType.face)) return BiometricKind.faceId;
      if (enrolled.contains(BiometricType.fingerprint)) {
        return BiometricKind.touchId;
      }
      // Android reports strength rather than type, and only strong biometrics
      // can unlock a Keystore key.
      if (enrolled.contains(BiometricType.strong)) return BiometricKind.android;
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<VoidResult> save(
    SavedCredentials credentials, {
    required String prompt,
  }) => _run(() async {
    final FlutterSecureStorage storage = _storage(prompt: prompt);
    // The Keychain outlives an uninstall, and an item left under an old
    // enrolment can neither be updated nor added over.
    await storage.delete(key: _key);
    await storage.write(
      key: _key,
      value: jsonEncode(<String, String>{
        'email': credentials.email,
        'password': credentials.password,
      }),
    );
  });

  @override
  Future<Result<SavedCredentials?>> read({required String prompt}) => _run(
    () async {
      final String? raw = await _storage(prompt: prompt).read(key: _key);
      if (raw == null) return null;
      final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
      return SavedCredentials(
        email: json['email'] as String,
        password: json['password'] as String,
      );
    },
  );

  @override
  Future<VoidResult> delete() => _run(() => _storage().delete(key: _key));

  Future<Result<T>> _run<T>(Future<T> Function() action) async {
    try {
      return Ok<T>(await action());
    } on PlatformException catch (error, stackTrace) {
      return Err<T>(
        BiometricFailure(
          _isCancel(error)
              ? BiometricFailureReason.canceled
              : BiometricFailureReason.unavailable,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } catch (error, stackTrace) {
      return Err<T>(
        BiometricFailure(
          BiometricFailureReason.unavailable,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  /// `errSecUserCanceled` on iOS; `BIOMETRIC_ERROR_CANCELED` and
  /// `BIOMETRIC_ERROR_USER_CANCELED` on Android, which the plugin reports only
  /// inside the message.
  static bool _isCancel(PlatformException error) =>
      error.details == -128 ||
      RegExp(
        r'Biometric authentication error \[(5|10)\]',
      ).hasMatch(error.message ?? '');
}
