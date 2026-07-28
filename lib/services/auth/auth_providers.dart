import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/firebase_options.dart';
import 'auth_service.dart';
import 'auth_user.dart';
import 'firebase/firebase_auth_service.dart';
import 'unconfigured_auth_service.dart';

/// Set to true by `bootstrap.dart` once `Firebase.initializeApp` has succeeded.
/// Overridden in tests to keep Firebase out of the widget tree entirely.
final Provider<bool> firebaseReadyProvider = Provider<bool>(
  (Ref ref) => false,
  name: 'firebaseReady',
);

/// **The swap point.** Everything else in the app depends on [AuthService],
/// never on a concrete implementation. To move off Firebase, return a different
/// class here (or override this provider in `ProviderScope`) — no other file
/// changes.
final Provider<AuthService> authServiceProvider = Provider<AuthService>((
  Ref ref,
) {
  final bool ready =
      ref.watch(firebaseReadyProvider) && DefaultFirebaseOptions.isConfigured;
  final AuthService service = ready
      ? FirebaseAuthService.instance()
      : UnconfiguredAuthService();
  ref.onDispose(service.dispose);
  return service;
}, name: 'authService');

/// The live authentication state. The auth gate watches this and nothing else.
final StreamProvider<AuthUser?> authStateProvider = StreamProvider<AuthUser?>((
  Ref ref,
) {
  return ref.watch(authServiceProvider).authStateChanges();
}, name: 'authState');

/// The signed-in user, or null. Synchronous view of [authStateProvider] that
/// falls back to the service's cached value before the stream's first event.
final Provider<AuthUser?> currentUserProvider = Provider<AuthUser?>((Ref ref) {
  return ref
      .watch(authStateProvider)
      .maybeWhen(
        data: (AuthUser? user) => user,
        orElse: () => ref.read(authServiceProvider).currentUser,
      );
}, name: 'currentUser');
