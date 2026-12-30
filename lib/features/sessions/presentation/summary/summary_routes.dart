import 'package:material_ui/material_ui.dart';

import '../driver_score_screen.dart';
import '../lap_times_screen.dart';
import '../session_analysis_screen.dart';

/// Where each card on the summary goes.
///
/// One place, so a drill-down that gets its own screen changes one line here
/// and the summary does not have to know.
abstract final class SummaryRoutes {
  static Route<void> driverScore(String sessionId) =>
      DriverScoreScreen.route(sessionId);

  static Route<void> laps(String sessionId) => LapTimesScreen.route(sessionId);

  static Route<void> timeLost(String sessionId) =>
      SessionAnalysisScreen.route(sessionId);

  static Route<void> turns(String sessionId) =>
      SessionAnalysisScreen.route(sessionId);
}
