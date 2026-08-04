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

  /// Full name when we have one, otherwise the username.
  String get displayName {
    final String full = <String?>[
      firstName,
      lastName,
    ].whereType<String>().join(' ').trim();
    return full.isEmpty ? username : full;
  }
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
