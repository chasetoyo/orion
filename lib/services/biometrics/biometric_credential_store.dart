import '../../core/result/result.dart';

/// What the phone calls its scan, so the copy can name it correctly.
enum BiometricKind { faceId, touchId, android }

/// An email and password, readable only after a biometric scan.
class SavedCredentials {
  const SavedCredentials({required this.email, required this.password});

  final String email;
  final String password;
}

/// One set of sign-in credentials, held behind the phone's biometrics.
///
/// Every [read] must prompt: a value cached after the first scan would let the
/// next person holding the phone in without one.
abstract interface class BiometricCredentialStore {
  /// Null when the phone has no biometrics or nothing enrolled.
  Future<BiometricKind?> availableKind();

  /// Replaces whatever was saved. Android prompts here as well as on [read].
  Future<VoidResult> save(
    SavedCredentials credentials, {
    required String prompt,
  });

  /// Null when nothing is saved, including when the OS discarded it because
  /// the enrolled faces or fingerprints changed.
  Future<Result<SavedCredentials?>> read({required String prompt});

  Future<VoidResult> delete();
}
