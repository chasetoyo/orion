import 'session_fixtures.dart';

/// `model.DriverCard`, as Perseus sends one.
///
/// A profile this driver can't see carries a short name and no photo.
Map<String, Object?> driverJson({
  String id = 'driver-1',
  String username = 'alex_r',
  String name = 'Alex Rivera',
  bool isPrivate = false,
  bool canView = true,
  String following = 'none',
  String followsYou = 'none',
}) => <String, Object?>{
  'id': id,
  'username': username,
  'display_name': name,
  'is_private': isPrivate,
  'can_view': canView,
  'following': following,
  'follows_you': followsYou,
};

Map<String, Object?> lockedDriverJson({
  String following = 'none',
  String followsYou = 'none',
}) => driverJson(
  name: 'Alex R.',
  isPrivate: true,
  canView: false,
  following: following,
  followsYou: followsYou,
);

/// `model.DriverProfile`: a card with the totals beside it.
Map<String, Object?> driverProfileJson(
  Map<String, Object?> driver, {
  int sessions = 1,
}) => <String, Object?>{
  ...driver,
  if (driver['can_view'] == true)
    'stats': <String, Object?>{
      'sessions': sessions,
      'tracks': 1,
      'laps': 8,
      'distance_m': 32000,
      'followers': 12,
      'following': 3,
    },
};

Map<String, Object?> driverPageJson(
  List<Map<String, Object?>> drivers, {
  int? total,
}) => <String, Object?>{
  'drivers': drivers,
  'total_count': total ?? drivers.length,
};

Map<String, Object?> socialJson({
  int followers = 0,
  int following = 0,
  int requests = 0,
}) => <String, Object?>{
  'followers': followers,
  'following': following,
  'requests': requests,
};

/// `model.SharedSession`: no vehicle, device or owner id beyond the card.
Map<String, Object?> sharedSessionJson({
  String id = sessionId,
  Map<String, Object?>? driver,
  String type = 'circuit',
  bool sharedWithYou = false,
  DateTime? computedAt,
}) => <String, Object?>{
  'id': id,
  'driver': driver ?? driverJson(following: 'following'),
  if (type == 'circuit') 'track_config_id': trackConfigId,
  'session_type': type,
  'status': 'closed',
  'started_at': '2026-07-20T14:00:00.000Z',
  'ended_at': '2026-07-20T14:22:00.000Z',
  'summary_status': 'ready',
  'shared_with_you': sharedWithYou,
  'summary': summaryBriefJson(
    computedAt: computedAt ?? DateTime.utc(2026, 7, 20, 15),
  ),
};

Map<String, Object?> sharedLayoutJson() => <String, Object?>{
  'id': trackConfigId,
  'track_id': 'their-track',
  'track_name': 'Hillside Raceway',
  'name': 'Full Course',
};

Map<String, Object?> sharedPageJson(
  List<Map<String, Object?>> sessions, {
  int? total,
}) => <String, Object?>{
  'sessions': sessions,
  'layouts': <Object?>[if (sessions.isNotEmpty) sharedLayoutJson()],
  'total_count': total ?? sessions.length,
};

Map<String, Object?> sharedSingleJson(Map<String, Object?> session) =>
    <String, Object?>{'session': session, 'layout': sharedLayoutJson()};
