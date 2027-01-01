import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:orion/features/sessions/application/playback_channel.dart';
import 'package:orion/features/sessions/application/playback_choices_controller.dart';

/// Opens every replay as if the driver had already set it up this way.
Override playbackOpenedOn({
  PlaybackTab tab = PlaybackTab.drive,
  List<String>? graphs,
  String? mapChannel = PlaybackChannel.speedId,
}) => playbackChoicesProvider.overrideWith(
  () => _Opened((tab: tab, graphs: graphs, mapChannel: mapChannel)),
);

class _Opened extends PlaybackChoicesController {
  _Opened(this._choices);

  final PlaybackChoices _choices;

  @override
  PlaybackChoices build(String sessionId) => _choices;
}
