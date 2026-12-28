import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'biometric_credential_store.dart';
import 'secure_biometric_credential_store.dart';

/// **The swap point.** Overridden in tests with an in-memory fake.
final Provider<BiometricCredentialStore> biometricCredentialStoreProvider =
    Provider<BiometricCredentialStore>(
      (Ref ref) => const SecureBiometricCredentialStore(),
      name: 'biometricCredentialStore',
    );

/// What this phone can scan, or null. Re-asked per screen, because a driver can
/// enrol a face in system settings while the app is open.
final AutoDisposeFutureProvider<BiometricKind?> biometricKindProvider =
    FutureProvider.autoDispose<BiometricKind?>(
      (Ref ref) => ref.watch(biometricCredentialStoreProvider).availableKind(),
      name: 'biometricKind',
    );
