import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/measurements.dart';
import '../../../services/api/models/api_shared_session.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/database/stored_track.dart';

/// The layouts other drivers' sessions were driven on, by id.
///
/// Apart from the catalog on the phone: one a driver made is theirs alone, and
/// must not turn up in this driver's track list for having been looked at.
class SharedLayouts extends Notifier<Map<String, StoredTrackConfig>> {
  @override
  Map<String, StoredTrackConfig> build() {
    ref.watch(currentUserProvider.select((AuthUser? user) => user?.id));
    return const <String, StoredTrackConfig>{};
  }

  void add(List<ApiSharedLayout> layouts) {
    final Map<String, StoredTrackConfig> added = <String, StoredTrackConfig>{
      for (final ApiSharedLayout layout in layouts)
        if (!_same(state[layout.id], layout)) layout.id: _stored(layout),
    };
    if (added.isEmpty) return;
    state = <String, StoredTrackConfig>{...state, ...added};
  }

  /// A page asks about the same session again and again, and the drawings are
  /// expensive to start over.
  static bool _same(StoredTrackConfig? held, ApiSharedLayout layout) {
    if (held == null) return false;
    final StoredTrackConfig now = _stored(layout);
    return held.name == now.name &&
        held.startLine == now.startLine &&
        held.finishLine == now.finishLine &&
        held.splitLines == now.splitLines &&
        held.corners == now.corners &&
        held.sampleDrivingLine == now.sampleDrivingLine;
  }

  static StoredTrackConfig _stored(ApiSharedLayout layout) => StoredTrackConfig(
    id: layout.id,
    trackId: layout.trackId,
    name: layout.name,
    isDefault: false,
    official: false,
    length: switch (layout.lengthM) {
      final double metres => Distance.fromMetres(metres),
      null => null,
    },
    direction: TrackDirection.fromApi(layout.direction),
    startLine: _text(layout.startLine),
    finishLine: _text(layout.finishLine),
    splitLines: _text(layout.splitLines),
    corners: _text(layout.corners),
    sampleDrivingLine: _text(layout.sampleDrivingLine),
  );

  static String? _text(Object? geometry) =>
      geometry == null ? null : jsonEncode(geometry);
}

final NotifierProvider<SharedLayouts, Map<String, StoredTrackConfig>>
sharedLayoutsProvider =
    NotifierProvider<SharedLayouts, Map<String, StoredTrackConfig>>(
      SharedLayouts.new,
      name: 'sharedLayouts',
    );
