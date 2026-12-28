import 'package:flutter/foundation.dart';

/// One engine channel to poll, described entirely by data.
///
/// Mirrors Spring's `PidDefinition` without naming it, for the same reason
/// every other service model exists: Spring is a vendor, and its types are
/// confined to `services/bluetooth/spring/`. The mapping happens there.
///
/// The decode is deliberately not a formula string:
///
/// ```text
/// raw   = big-endian integer over the first [byteCount] response bytes
/// value = raw * scale + offset
/// ```
///
/// That covers essentially every PID a driver will copy off a forum — engine
/// RPM is `scale: 0.25`, a coolant temperature is `offset: -40`, and a boost
/// PID quoted as `(A*256+B)/8 - 48` is `byteCount: 2, scale: 0.125,
/// offset: -48`. It cannot express a bitfield, which is the price of never
/// having to evaluate a user-typed expression in the middle of a session.
@immutable
class ObdChannel {
  const ObdChannel({
    required this.name,
    required this.unit,
    required this.mode,
    required this.pidHex,
    this.byteCount = 1,
    this.signed = false,
    this.scale = 1,
    this.offset = 0,
    this.header,
    this.minInterval = Duration.zero,
    this.isStandard = false,
    this.sharedOnly = false,
    this.alternatePidHex,
  });

  factory ObdChannel.fromJson(Map<String, Object?> json) {
    return ObdChannel(
      name: json['name']! as String,
      unit: (json['unit'] as String?) ?? '',
      mode: (json['mode'] as num).toInt(),
      pidHex: json['pid']! as String,
      byteCount: (json['bytes'] as num?)?.toInt() ?? 1,
      signed: (json['signed'] as bool?) ?? false,
      scale: (json['scale'] as num?)?.toDouble() ?? 1,
      offset: (json['offset'] as num?)?.toDouble() ?? 0,
      header: json['header'] as String?,
      minInterval: Duration(
        milliseconds: (json['min_interval_ms'] as num?)?.toInt() ?? 0,
      ),
      isStandard: (json['standard'] as bool?) ?? false,
      sharedOnly: (json['shared_only'] as bool?) ?? false,
      alternatePidHex: json['alternate_pid'] as String?,
    );
  }

  /// Doubles as the identity of the channel **and** the exported column
  /// header, so it reads as a heading rather than an identifier.
  ///
  /// Using it as the key means renaming a channel starts a new column rather
  /// than continuing the old one. Accepted: the alternative is a hidden slug
  /// the driver cannot see in the file they open.
  final String name;

  final String unit;
  final int mode;

  /// The PID as hex digits without the mode, e.g. `'0C'` or `'1E1C'`.
  final String pidHex;

  final int byteCount;
  final bool signed;
  final double scale;
  final double offset;

  /// `ATSH` target for a physically-addressed PID, or null for the
  /// protocol's own functional header.
  final String? header;

  /// Floor on this channel's polling period. Every request one channel makes
  /// is a request another does not get.
  final Duration minInterval;

  /// Whether this came from the built-in catalogue rather than being typed in.
  /// Only affects the editor, which will not let a standard channel be edited
  /// into something the name no longer describes.
  final bool isStandard;

  /// Whether this is read only when it can ride along in another channel's
  /// request. Where it cannot, it is left out so it never slows the rest.
  final bool sharedOnly;

  /// Asked for instead when the car refuses [pidHex]: the standard lets a car
  /// report a few readings under either of two PIDs.
  final String? alternatePidHex;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'unit': unit,
    'mode': mode,
    'pid': pidHex,
    'bytes': byteCount,
    'signed': signed,
    'scale': scale,
    'offset': offset,
    if (header != null) 'header': header,
    'min_interval_ms': minInterval.inMilliseconds,
    'standard': isStandard,
    if (sharedOnly) 'shared_only': true,
    if (alternatePidHex != null) 'alternate_pid': alternatePidHex,
  };

  /// The hex actually sent to the adapter, for the editor to show.
  String get requestHex =>
      '${mode.toRadixString(16).padLeft(2, '0').toUpperCase()}'
      '${pidHex.toUpperCase()}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ObdChannel &&
          other.name == name &&
          other.unit == unit &&
          other.mode == mode &&
          other.pidHex == pidHex &&
          other.byteCount == byteCount &&
          other.signed == signed &&
          other.scale == scale &&
          other.offset == offset &&
          other.header == header &&
          other.minInterval == minInterval &&
          other.isStandard == isStandard &&
          other.sharedOnly == sharedOnly &&
          other.alternatePidHex == alternatePidHex;

  @override
  int get hashCode => Object.hash(
    name,
    unit,
    mode,
    pidHex,
    byteCount,
    signed,
    scale,
    offset,
    header,
    minInterval,
    isStandard,
    sharedOnly,
    alternatePidHex,
  );
}

/// The manufacturer-specific channels of one car platform.
@immutable
class ObdChannelGroup {
  const ObdChannelGroup({required this.name, required this.channels});

  /// The platform's own name, which the editor shows as the section title.
  final String name;

  final List<ObdChannel> channels;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ObdChannelGroup &&
          other.name == name &&
          listEquals(other.channels, channels);

  @override
  int get hashCode => Object.hash(name, Object.hashAll(channels));
}
