import 'package:flutter/foundation.dart';

import 'json.dart';

/// Where one driver stands with another.
enum FollowState {
  none,

  /// Asked, and not answered yet.
  requested,
  following;

  static FollowState fromApi(String? value) => switch (value) {
    'requested' => FollowState.requested,
    'following' => FollowState.following,
    _ => FollowState.none,
  };
}

/// Who can see a driver's profile, and the sessions that go with it.
enum ProfileVisibility {
  /// Followers the driver accepted.
  private,

  /// Anyone signed in to Orion.
  public;

  /// Private unless the server says public, so that a value this build doesn't
  /// know never reads as more open than it is.
  static ProfileVisibility fromApi(String? value) =>
      value == 'public' ? ProfileVisibility.public : ProfileVisibility.private;

  String get apiValue => name;
}

/// `model.DriverCard`: another driver, as this one may see them.
///
/// Until the profile can be seen the server sends a short name ("Alex R.") and
/// no photo, so there is nothing here to hold back.
@immutable
class ApiDriver {
  const ApiDriver({
    required this.id,
    required this.username,
    required this.displayName,
    this.photoUrl,
    this.isPrivate = true,
    this.canView = false,
    this.following = FollowState.none,
    this.followsYou = FollowState.none,
  });

  factory ApiDriver.fromJson(Map<String, Object?> json) {
    final String username = json.string('username');
    final String? name = json.stringOrNull('display_name')?.trim();
    return ApiDriver(
      id: json.string('id'),
      username: username,
      displayName: name == null || name.isEmpty ? username : name,
      photoUrl: json.stringOrNull('photo_url'),
      isPrivate: json['is_private'] != false,
      canView: json.boolean('can_view'),
      following: FollowState.fromApi(json.stringOrNull('following')),
      followsYou: FollowState.fromApi(json.stringOrNull('follows_you')),
    );
  }

  final String id;
  final String username;
  final String displayName;

  /// Changes with the photo, which is what makes it the key the photo is kept
  /// under. Never fetched as an address: see `SharingApi.photo`.
  final String? photoUrl;

  final bool isPrivate;

  /// Whether the profile and its sessions can be opened.
  final bool canView;

  final FollowState following;
  final FollowState followsYou;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiDriver &&
          other.id == id &&
          other.username == username &&
          other.displayName == displayName &&
          other.photoUrl == photoUrl &&
          other.isPrivate == isPrivate &&
          other.canView == canView &&
          other.following == following &&
          other.followsYou == followsYou;

  @override
  int get hashCode => Object.hash(
    id,
    username,
    displayName,
    photoUrl,
    isPrivate,
    canView,
    following,
    followsYou,
  );
}

/// `model.SharedStats`: totals over the sessions this driver can open.
@immutable
class ApiSharedStats {
  const ApiSharedStats({
    this.sessions = 0,
    this.tracks = 0,
    this.laps = 0,
    this.distanceM = 0,
    this.followers = 0,
    this.following = 0,
  });

  factory ApiSharedStats.fromJson(Map<String, Object?> json) => ApiSharedStats(
    sessions: json.integerOrNull('sessions') ?? 0,
    tracks: json.integerOrNull('tracks') ?? 0,
    laps: json.integerOrNull('laps') ?? 0,
    distanceM: json.doubleOrNull('distance_m') ?? 0,
    followers: json.integerOrNull('followers') ?? 0,
    following: json.integerOrNull('following') ?? 0,
  );

  final int sessions;
  final int tracks;
  final int laps;
  final double distanceM;
  final int followers;
  final int following;
}

/// `model.DriverProfile`.
@immutable
class ApiDriverProfile {
  const ApiDriverProfile({required this.driver, this.stats});

  factory ApiDriverProfile.fromJson(Map<String, Object?> json) =>
      ApiDriverProfile(
        driver: ApiDriver.fromJson(json),
        stats: switch (json.objectOrNull('stats')) {
          final Map<String, Object?> stats => ApiSharedStats.fromJson(stats),
          null => null,
        },
      );

  final ApiDriver driver;

  /// Null while the profile can't be seen.
  final ApiSharedStats? stats;
}

/// `model.SocialCounts`.
@immutable
class ApiSocialCounts {
  const ApiSocialCounts({
    this.followers = 0,
    this.following = 0,
    this.requests = 0,
  });

  factory ApiSocialCounts.fromJson(Map<String, Object?> json) =>
      ApiSocialCounts(
        followers: json.integerOrNull('followers') ?? 0,
        following: json.integerOrNull('following') ?? 0,
        requests: json.integerOrNull('requests') ?? 0,
      );

  final int followers;
  final int following;

  /// Follow requests waiting for this driver's answer.
  final int requests;

  @override
  bool operator ==(Object other) =>
      other is ApiSocialCounts &&
      other.followers == followers &&
      other.following == following &&
      other.requests == requests;

  @override
  int get hashCode => Object.hash(followers, following, requests);
}

/// One page of a list, and how many there are in all.
typedef ApiPage<T> = ({List<T> items, int total});
