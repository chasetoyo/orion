import 'package:flutter/foundation.dart';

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
    this.gender,
    this.birthday,
    this.heightCm,
    this.weightKg,
    this.profilePhotoUrl,
  });

  factory ApiProfile.fromJson(Map<String, Object?> json) {
    return ApiProfile(
      id: json.string('id'),
      userId: json.string('user_id'),
      username: json.string('username'),
      firstName: json.stringOrNull('first_name'),
      lastName: json.stringOrNull('last_name'),
      gender: json.stringOrNull('gender'),
      birthday: json.dateOrNull('birthday'),
      heightCm: json.doubleOrNull('height_cm'),
      weightKg: json.doubleOrNull('weight_kg'),
      profilePhotoUrl: json.stringOrNull('profile_photo_url'),
    );
  }

  final String id;
  final String userId;
  final String username;
  final String? firstName;
  final String? lastName;
  final String? gender;
  final DateTime? birthday;
  final double? heightCm;
  final double? weightKg;
  final String? profilePhotoUrl;

  /// The wire shape, as the server would have sent it.
  ///
  /// Round-trips through [ApiProfile.fromJson] so the profile survives a
  /// launch with no signal — see `ProfileCache`. The birthday is written as a
  /// midnight-UTC timestamp rather than a bare date because that is what
  /// Perseus sends and what `dateOrNull` is written to read; a bare date would
  /// come back a day early west of Greenwich. Writes go through [ProfileInput]
  /// instead, which is a different shape on purpose.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'user_id': userId,
    'username': username,
    'first_name': firstName,
    'last_name': lastName,
    'gender': gender,
    'birthday': birthday == null
        ? null
        : '${formatApiDate(birthday!)}T00:00:00Z',
    'height_cm': heightCm,
    'weight_kg': weightKg,
    'profile_photo_url': profilePhotoUrl,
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
  /// must not rebuild the screens watching this. Cheap: ten scalar fields.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiProfile &&
          other.id == id &&
          other.userId == userId &&
          other.username == username &&
          other.firstName == firstName &&
          other.lastName == lastName &&
          other.gender == gender &&
          other.birthday == birthday &&
          other.heightCm == heightCm &&
          other.weightKg == weightKg &&
          other.profilePhotoUrl == profilePhotoUrl;

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    username,
    firstName,
    lastName,
    gender,
    birthday,
    heightCm,
    weightKg,
    profilePhotoUrl,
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
    this.gender,
    this.birthday,
    this.heightCm,
    this.weightKg,
  });

  final String? username;
  final String? firstName;
  final String? lastName;
  final String? gender;
  final DateTime? birthday;
  final double? heightCm;
  final double? weightKg;

  Map<String, Object?> toJson() => pruneNulls(<String, Object?>{
    'username': username,
    'first_name': firstName,
    'last_name': lastName,
    'gender': gender,
    'birthday': birthday == null ? null : formatApiDate(birthday!),
    'height_cm': heightCm,
    'weight_kg': weightKg,
  });
}
