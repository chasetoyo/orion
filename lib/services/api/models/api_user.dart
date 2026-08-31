import 'package:flutter/foundation.dart';

import 'json.dart';

/// `model.User` — the backend's record for an identity, keyed by the provider
/// id and given an internal UUID that everything else references.
@immutable
class ApiUser {
  const ApiUser({
    required this.id,
    required this.firebaseAuthId,
    this.createdAt,
    this.updatedAt,
    this.deleted = false,
  });

  factory ApiUser.fromJson(Map<String, Object?> json) {
    return ApiUser(
      id: json.string('id'),
      firebaseAuthId: json.string('firebase_auth_id'),
      createdAt: json.dateTimeOrNull('created_at'),
      updatedAt: json.dateTimeOrNull('updated_at'),
      deleted: json.boolean('deleted'),
    );
  }

  /// Internal UUID. This — not [firebaseAuthId] — is what other endpoints take.
  final String id;

  /// The identity-provider subject. Named for Firebase by the API contract; the
  /// app treats it as an opaque provider id.
  final String firebaseAuthId;

  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool deleted;

  /// The wire shape, as the server would have sent it.
  ///
  /// Round-trips through [ApiUser.fromJson] so the identity survives a launch
  /// with no signal — see `ProfileCache`. Nothing posts this: the API has no
  /// endpoint that takes a user.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'firebase_auth_id': firebaseAuthId,
    'created_at': createdAt?.toUtc().toIso8601String(),
    'updated_at': updatedAt?.toUtc().toIso8601String(),
    'deleted': deleted,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ApiUser && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
