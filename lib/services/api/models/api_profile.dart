import 'package:flutter/foundation.dart';

import 'api_driver.dart';
import 'json.dart';

/// `model.Profile` — the user-facing half of an account.
@immutable
class ApiProfile {
  const ApiProfile({
    required this.id,
    required this.userId,
    required this.username,
    this.firstName,
    this.lastName,
    this.profilePhotoUrl,
    this.visibility = ProfileVisibility.private,
  });

  factory ApiProfile.fromJson(Map<String, Object?> json) {
    return ApiProfile(
      id: json.string('id'),
      userId: json.string('user_id'),
      username: json.string('username'),
      firstName: json.stringOrNull('first_name'),
      lastName: json.stringOrNull('last_name'),
      profilePhotoUrl: json.stringOrNull('profile_photo_url'),
      visibility: ProfileVisibility.fromApi(json.stringOrNull('visibility')),
    );
  }

  final String id;
  final String userId;
  final String username;
  final String? firstName;
  final String? lastName;

  /// Null when there is no photo. Changes whenever the photo does, which is
  /// what makes it the key the photo is kept under on this device.
  final String? profilePhotoUrl;

  final ProfileVisibility visibility;

  /// The wire shape, as the server would have sent it.
  ///
  /// Round-trips through [ApiProfile.fromJson] so the profile survives a
  /// launch with no signal — see `ProfileCache`. Writes go through
  /// [ProfileInput] instead, which is a different shape on purpose.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'user_id': userId,
    'username': username,
    'first_name': firstName,
    'last_name': lastName,
    'profile_photo_url': profilePhotoUrl,
    'visibility': visibility.apiValue,
  };

  /// Full name when we have one, otherwise the username.
  String get displayName {
    final String full = <String?>[
      firstName,
      lastName,
    ].whereType<String>().join(' ').trim();
    return full.isEmpty ? username : full;
  }

  /// Value equality, because a background refresh that finds nothing changed
  /// must not rebuild the screens watching this. Cheap: seven scalar fields.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiProfile &&
          other.id == id &&
          other.userId == userId &&
          other.username == username &&
          other.firstName == firstName &&
          other.lastName == lastName &&
          other.profilePhotoUrl == profilePhotoUrl &&
          other.visibility == visibility;

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    username,
    firstName,
    lastName,
    profilePhotoUrl,
    visibility,
  );
}

/// `model.CreateProfileInput` / `model.UpdateProfileInput`.
///
/// Every field is nullable and nulls are pruned on serialization, so the same
/// class serves the POST (create) and PUT (partial update) endpoints.
@immutable
class ProfileInput {
  const ProfileInput({
    this.username,
    this.firstName,
    this.lastName,
    this.visibility,
  });

  final String? username;
  final String? firstName;
  final String? lastName;
  final ProfileVisibility? visibility;

  Map<String, Object?> toJson() => pruneNulls(<String, Object?>{
    'username': username,
    'first_name': firstName,
    'last_name': lastName,
    'visibility': visibility?.apiValue,
  });
}
