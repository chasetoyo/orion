import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:flutter/widgets.dart';

import '../session_replay.dart';

/// [SessionReplay] backed by Microsoft Clarity.
///
/// Clarity redraws the screen into a list of commands at most once a second,
/// and only after something on it changed. It never throws, and it doesn't
/// start on a phone that is offline at launch.
class ClaritySessionReplay implements SessionReplay {
  ClaritySessionReplay(this._projectId);

  final String _projectId;
  bool _hasUser = false;

  @override
  void start(BuildContext context) {
    // Usage only, and never the phone's advertising id.
    Clarity.consent(false, true);
    Clarity.initialize(
      context,
      ClarityConfig(projectId: _projectId, logLevel: LogLevel.None),
    );
  }

  @override
  void pause() => Clarity.pause();

  @override
  void resume() => Clarity.resume();

  @override
  void showScreen(String name) => Clarity.setCurrentScreenName(name);

  @override
  void setUser(String? id) {
    if (id != null) {
      Clarity.setCustomUserId(id);
    } else if (_hasUser) {
      // Whoever signs in next gets a recording of their own.
      Clarity.startNewSession((String _) {});
    }
    _hasUser = id != null;
  }
}
