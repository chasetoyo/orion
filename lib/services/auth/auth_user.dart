import 'package:flutter/foundation.dart';

/// The signed-in identity, expressed in terms this app owns.
///
/// Deliberately provider-neutral: no Firebase types cross this boundary, so
/// replacing the identity provider is a matter of writing one new
/// [AuthService] implementation that produces this same shape.
@immutable
class AuthUser {
  const AuthUser({
    required this.id,
    this.email,
    this.displayName,
    this.photoUrl,
    this.isEmailVerified = false,
  });

  /// Stable provider-side identifier. Perseus stores this as
  /// `users.firebase_auth_id` and maps it to an internal UUID.
  final String id;

  final String? email;
  final String? displayName;
  final String? photoUrl;
  final bool isEmailVerified;

  /// Best available human label, falling back through the fields we have.
  String get label => displayName?.trim().isNotEmpty ?? false
      ? displayName!.trim()
      : (email ?? id);

  AuthUser copyWith({
    String? displayName,
    String? photoUrl,
    bool? isEmailVerified,
  }) {
    return AuthUser(
      id: id,
      email: email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthUser &&
          other.id == id &&
          other.email == email &&
          other.displayName == displayName &&
          other.photoUrl == photoUrl &&
          other.isEmailVerified == isEmailVerified;

  @override
  int get hashCode =>
      Object.hash(id, email, displayName, photoUrl, isEmailVerified);

  @override
  String toString() => 'AuthUser($id, $email)';
}
