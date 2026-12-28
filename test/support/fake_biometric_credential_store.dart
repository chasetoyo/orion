import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/services/biometrics/biometric_credential_store.dart';

/// Holds the credentials in memory; every scan passes unless [nextFailure] is
/// set.
class FakeBiometricCredentialStore implements BiometricCredentialStore {
  FakeBiometricCredentialStore({this.kind = BiometricKind.faceId, this.saved});

  final BiometricKind? kind;
  SavedCredentials? saved;

  /// Returned by the next save or read, then cleared.
  AppFailure? nextFailure;

  @override
  Future<BiometricKind?> availableKind() async => kind;

  @override
  Future<VoidResult> save(
    SavedCredentials credentials, {
    required String prompt,
  }) async {
    final AppFailure? failure = _takeFailure();
    if (failure != null) return Err<void>(failure);
    saved = credentials;
    return const Ok<void>(null);
  }

  @override
  Future<Result<SavedCredentials?>> read({required String prompt}) async {
    final AppFailure? failure = _takeFailure();
    if (failure != null) return Err<SavedCredentials?>(failure);
    return Ok<SavedCredentials?>(saved);
  }

  @override
  Future<VoidResult> delete() async {
    saved = null;
    return const Ok<void>(null);
  }

  AppFailure? _takeFailure() {
    final AppFailure? failure = nextFailure;
    nextFailure = null;
    return failure;
  }
}
