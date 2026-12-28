import 'package:flutter/foundation.dart';

/// Every engine channel's most recent value, as of one new reading.
///
/// Accumulated rather than emitted one reading at a time. An ELM327 answers
/// one PID per round trip, so a per-reading stream would hand the recorder
/// single values it would have to reassemble into a row anyway — and each
/// sample it writes needs the whole picture, not whichever channel happened
/// to answer last.
@immutable
class ObdSnapshot {
  const ObdSnapshot({
    required this.values,
    required this.at,
    this.retired = const <String>[],
    this.skipped = const <String>[],
  });

  /// Channel name to value. Keys are [ObdChannel.name], which is also the
  /// exported column header.
  final Map<String, double> values;

  /// When the reading that produced this snapshot was taken — the adapter's
  /// moment, not the moment the recorder read it.
  final DateTime at;

  /// Channels the poller gave up on, because the vehicle does not implement
  /// them. Surfaced so the editor can say which rather than leaving a driver
  /// wondering why a column is empty.
  final List<String> retired;

  /// Channels left out because this adapter or car answers only one channel
  /// per request. See [ObdChannel.sharedOnly].
  final List<String> skipped;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ObdSnapshot &&
          other.at == at &&
          mapEquals(other.values, values) &&
          listEquals(other.retired, retired) &&
          listEquals(other.skipped, skipped);

  @override
  int get hashCode => Object.hash(
    at,
    Object.hashAll(values.keys),
    Object.hashAll(values.values),
  );

  @override
  String toString() => 'ObdSnapshot($values @ $at)';
}
