import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../services/api/models/api_driver_stats.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/api/models/api_user.dart';

/// The last known answers to `GET /users/me`, `GET /profiles/{id}` and
/// `GET /me/stats`.
///
/// Who the driver is does not change between launches, but the two round trips
/// that establish it used to run on every one of them — and with no signal
/// they never finished, so Settings and the profile screen showed a spinner
/// and then an error about a name the app had already been told a hundred
/// times. This holds the answers so those screens can open on what is
/// certainly still true and refresh behind it.
///
/// **Reads are synchronous**, which is the whole point: a cached profile is
/// returned in the same turn the provider builds, so nothing flashes a
/// skeleton on the way to a value it already had.
///
/// Every entry is keyed to the identity they describes and refuses to answer
/// for another one — belt and braces beside sign-out, which clears the store
/// anyway. Nothing here is authoritative: a cache miss or a shape that no
/// longer parses is simply a fetch, never an error.
class ProfileCache {
  const ProfileCache(this._store);

  /// Keyed by nothing but their purpose. Sign-out wipes every key it isn't
  /// told to keep, so a second account on the same handset never sees these.
  static const String userKey = 'profile.cache.user';
  static const String profileKey = 'profile.cache.profile';

  static const String statsKey = 'profile.cache.stats';

  final KeyValueStore _store;

  /// The stored backend user, if it belongs to [firebaseAuthId].
  ApiUser? readUser(String firebaseAuthId) {
    final ApiUser? user = _read(userKey, ApiUser.fromJson);
    return user?.firebaseAuthId == firebaseAuthId ? user : null;
  }

  Future<void> writeUser(ApiUser user) =>
      _store.setString(userKey, jsonEncode(user.toJson()));

  /// The stored profile for [userId], or null if nothing is stored for them.
  ///
  /// The return is doubly optional on purpose. `null` is a miss — go and ask.
  /// A [CachedProfile] holding a null [CachedProfile.profile] is a *hit* that
  /// records the 404: this account has no profile, which is the normal state
  /// of a new sign-up and an answer worth remembering, or a driver who never
  /// filled one in pays two round trips per launch to be told so again.
  CachedProfile? readProfile(String userId) {
    final Map<String, Object?>? stored = _decode(profileKey);
    if (stored == null || stored['user_id'] != userId) return null;

    final Object? profile = stored['profile'];
    if (profile == null) return const CachedProfile(null);
    if (profile is! Map<String, Object?>) return null;
    try {
      return CachedProfile(ApiProfile.fromJson(profile));
    } catch (_) {
      return null;
    }
  }

  Future<void> writeProfile({
    required String userId,
    required ApiProfile? profile,
  }) {
    return _store.setString(
      profileKey,
      jsonEncode(<String, Object?>{
        'user_id': userId,
        'profile': profile?.toJson(),
      }),
    );
  }

  /// The last totals fetched for [firebaseAuthId].
  ApiDriverStats? readStats(String firebaseAuthId) {
    final Map<String, Object?>? stored = _decode(statsKey);
    final Object? stats = stored?['stats'];
    if (stored?['firebase_auth_id'] != firebaseAuthId) return null;
    return stats is Map<String, Object?>
        ? ApiDriverStats.fromJson(stats)
        : null;
  }

  Future<void> writeStats({
    required String firebaseAuthId,
    required ApiDriverStats stats,
  }) {
    return _store.setString(
      statsKey,
      jsonEncode(<String, Object?>{
        'firebase_auth_id': firebaseAuthId,
        'stats': stats.toJson(),
      }),
    );
  }

  T? _read<T>(String key, T Function(Map<String, Object?>) fromJson) {
    final Map<String, Object?>? json = _decode(key);
    if (json == null) return null;
    try {
      return fromJson(json);
    } catch (_) {
      // A stored shape this build no longer understands. Not an error —
      // there is a network and a parser that will produce a fresh one.
      return null;
    }
  }

  Map<String, Object?>? _decode(String key) {
    final String? raw = _store.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}

/// A cache hit, wrapping the nullable thing that was hit.
///
/// Exists so `readProfile` can say "nothing stored" and "stored: no profile"
/// with two different values instead of one ambiguous null.
@immutable
class CachedProfile {
  const CachedProfile(this.profile);

  final ApiProfile? profile;
}

final Provider<ProfileCache> profileCacheProvider = Provider<ProfileCache>(
  (Ref ref) => ProfileCache(ref.watch(keyValueStoreProvider)),
  name: 'profileCache',
);
