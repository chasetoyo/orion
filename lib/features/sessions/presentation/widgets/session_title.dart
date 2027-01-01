import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_session.dart';
import '../../../../services/database/stored_session.dart';
import '../../../lap_timer/presentation/widgets/session_type_display.dart';

/// What a session is called on screen.
///
/// A drive with no track is named by its discipline. "Unknown track" reads as
/// a sync fault, and a free drive is not one.
String sessionTitle(StoredSession session, AppStrings strings) =>
    nameSession(session.trackName, session.sessionType, strings);

String nameSession(String? trackName, SessionType? type, AppStrings strings) =>
    trackName ??
    (type != null && !type.timesLaps
        ? type.label(strings)
        : strings.sessionsUnknownTrack);
