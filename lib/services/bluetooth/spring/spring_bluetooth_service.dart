import 'dart:async';
import 'dart:io';

// Every package re-exports ble_core, so `hide` keeps the shared types coming
// from exactly one of them rather than ambiguously from both.
// `hide` rather than a prefix: Orion has its own DeviceInformation, and this
// file's job is to translate between the two. The Spring one comes in below
// under a prefix so the mapping reads as the boundary crossing it is.
import 'package:dragy_ble/dragy_ble.dart'
    show DragyClient, GnssReading, UbxStreamClient, dragyProfile;
import 'package:elm327_obd_bluetooth/elm327_obd_bluetooth.dart'
    hide DeviceInformation, readDeviceInformation;
import 'package:elm327_obd_vehicle_pids/subaru.dart';
import 'package:elm327_obd_vehicle_pids/toyota.dart';
import 'package:elm327_obd_vehicle_pids/vehicle_profile.dart';
import 'package:flutter/foundation.dart';
import 'package:racebox_ble/racebox_ble.dart'
    show RaceBoxClient, RaceBoxData, raceBoxProfile, raceBoxSerialFrom;
import 'package:racebox_ble/racebox_ble.dart'
    as spring
    show DeviceInformation, readDeviceInformation;

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measured_acceleration.dart';
import '../../../core/units/position_fix.dart';
import '../../api/models/api_device.dart';
import '../../obd/derived_channels.dart';
import '../../obd/obd_channel.dart';
import '../../obd/obd_snapshot.dart';
import '../bluetooth_service.dart';
import '../device_battery.dart';
import '../device_gps_signal.dart';
import '../device_information.dart';
import '../device_link.dart';
import '../discovered_device.dart';
import '../shared_device_feed.dart';

/// [BluetoothService] backed by Spring's `ble_core`.
///
/// One of only two files permitted to import Spring — the other is
/// `bluetooth_providers.dart`, which names the backend to construct. Nothing
/// else may import `package:elm327_obd_bluetooth` or the `package:ble_core`
/// types it re-exports. Everything above it names Orion's own
/// types and its `Result`/`AppFailure` pair, so replacing Spring — or
/// swapping the BLE stack underneath it — is one new class and one line in
/// `bluetooth_providers.dart`.
class SpringBluetoothService implements BluetoothService {
  SpringBluetoothService(
    this._backend, {
    Duration connectTimeout = _defaultConnectTimeout,
    Duration obdInitTimeout = _defaultObdInitTimeout,
  }) : _connectTimeout = connectTimeout,
       _obdInitTimeout = obdInitTimeout;

  final BleBackend _backend;

  /// How long opening a link may take before it is abandoned.
  ///
  /// Generous, because it covers the whole handshake — connect, MTU, service
  /// discovery and the CCCD write — on a phone that may be doing all of it
  /// while a scan for the other paired device is still settling. It is a
  /// backstop against a stall, not a latency budget. Injectable so a test can
  /// reach the stall in milliseconds rather than half a minute.
  final Duration _connectTimeout;

  /// How long the ELM327 AT init sequence may take before the adapter is
  /// treated as unresponsive.
  ///
  /// Six commands, each a round trip over BLE to a device that resets itself
  /// on the first one. Slow adapters are common and a session is already
  /// recording by the time this runs, so the bound is loose. Also how long any
  /// one command after it may go unanswered.
  final Duration _obdInitTimeout;

  /// How long a device being paired gets to answer one command before it is
  /// taken for something other than an adapter. Short, because it is spent
  /// watching a spinner over a wrong pick.
  Duration get _adapterReplyTimeout => _obdInitTimeout ~/ 4;

  static const Duration _defaultConnectTimeout = Duration(seconds: 30);
  static const Duration _defaultObdInitTimeout = Duration(seconds: 20);

  final Map<String, DeviceLinkState> _links = <String, DeviceLinkState>{};
  final Map<String, BleConnection> _connections = <String, BleConnection>{};
  final Map<String, String> _platformIds = <String, String>{};
  final Map<String, StreamSubscription<BleConnectionState>> _linkWatchers =
      <String, StreamSubscription<BleConnectionState>>{};
  final StreamController<Map<String, DeviceLinkState>> _linkStates =
      StreamController<Map<String, DeviceLinkState>>.broadcast();

  final Map<String, bool> _carAnswers = <String, bool>{};
  final StreamController<Map<String, bool>> _carAnswerStates =
      StreamController<Map<String, bool>>.broadcast();

  /// One live feed of fixes per GPS device, shared by everything watching it.
  ///
  /// See [SharedDeviceFeed] for why the link outlives its subscribers. Keyed
  /// by hardware id, never by platform id, because the platform id is not
  /// stable on iOS.
  final Map<String, SharedDeviceFeed<PositionFix>> _gpsFeeds =
      <String, SharedDeviceFeed<PositionFix>>{};

  /// Hardware ids whose current GPS feed opened its own connection,
  /// rather than riding the standby link. Only this feed is allowed to tear
  /// down [_links]/[_platformIds] when it closes — one it borrowed from
  /// standby is still standby's to manage.
  final Set<String> _feedOwnedLinks = <String>{};

  /// Hardware ids currently being reached — scanned for and connected to —
  /// by either [connect]/[verify]'s own attempt or a GPS feed's
  /// [_openFreshGpsLink], whichever got there first.
  ///
  /// A concurrent caller joins the one already running rather than starting
  /// a second scan+connect at the same peripheral. [_discoveryLock] only
  /// serialises the *scanning*; the peripheral itself still only grants one
  /// central, so without this a reconnect sweep and a session's telemetry
  /// request reaching for the same RaceBox at launch would have one of them
  /// come back "not found" and never try again — the lap timer's readiness
  /// tile stayed on "Acquiring" forever that way, even though the devices
  /// screen, riding whichever attempt won, showed a live signal the whole
  /// time.
  final Map<String, Future<void>> _connecting = <String, Future<void>>{};

  final Map<String, DeviceBattery> _batteries = <String, DeviceBattery>{};

  /// The decoder on each linked GPS device. One per link, so battery, signal
  /// and fixes all come from a single decode of each packet.
  final Map<String, _GpsLink> _gpsLinks = <String, _GpsLink>{};

  /// The set-up conversation with each linked adapter. One per link, so the
  /// channel screen, a one-shot test and a session take turns on it.
  final Map<String, _ObdSession> _obdSessions = <String, _ObdSession>{};

  /// When each link opened, for the log line when it drops.
  final Map<String, DateTime> _linkedAt = <String, DateTime>{};

  /// What each device last advertised as. The only thing that tells a RaceBox
  /// Micro from a Mini — see [_reportsCharge].
  final Map<String, String> _advertisedNames = <String, String>{};

  final StreamController<Map<String, DeviceBattery>> _batteryStates =
      StreamController<Map<String, DeviceBattery>>.broadcast();

  final Map<String, DeviceGpsSignal> _gpsSignals = <String, DeviceGpsSignal>{};
  final StreamController<Map<String, DeviceGpsSignal>> _gpsSignalStates =
      StreamController<Map<String, DeviceGpsSignal>>.broadcast();

  final Map<String, DeviceInformation> _deviceInformation =
      <String, DeviceInformation>{};
  final StreamController<Map<String, DeviceInformation>>
  _deviceInformationStates =
      StreamController<Map<String, DeviceInformation>>.broadcast();

  @override
  Future<BluetoothAvailability> availability() async {
    // `ble_core`'s reading of `adapterOff` on a cold launch can be iOS's
    // `CBCentralManager` still settling out of its transient `unknown` state
    // rather than the radio genuinely being off — see the note on
    // [_availabilitySettleAttempts]. A radio that really is off keeps
    // reporting it every time, so the retry costs nothing there beyond a
    // fraction of a second before this method would have returned anyway.
    for (int attempt = 0; attempt < _availabilitySettleAttempts; attempt++) {
      final BleAvailability result = await _backend.availability();
      if (result != BleAvailability.adapterOff) return _toAvailability(result);
      if (attempt < _availabilitySettleAttempts - 1) {
        await Future<void>.delayed(_availabilitySettleDelay);
      }
    }
    return BluetoothAvailability.adapterOff;
  }

  /// How many times [availability] re-checks a reported `adapterOff` before
  /// trusting it.
  ///
  /// `CBCentralManager` typically leaves `unknown` within milliseconds of
  /// being created, so four attempts spaced 200ms apart — under a second
  /// total — comfortably covers that without making a driver whose radio is
  /// truly off wait long for the honest answer.
  static const int _availabilitySettleAttempts = 4;
  static const Duration _availabilitySettleDelay = Duration(milliseconds: 200);

  @override
  Future<BluetoothAvailability> request() async =>
      _toAvailability(await _backend.requestPermissions());

  @override
  Future<void> openAppSettings() => _backend.openAppSettings();

  @override
  Stream<DiscoveredDevice> scan(ApiDeviceType type, {bool showAll = false}) {
    final DeviceProfile? profile = switch (type) {
      ApiDeviceType.veepeak => showAll ? _anyNamedDevice : _knownAdapters,
      _ => _profilesFor(type).firstOrNull,
    };
    if (profile == null) return const Stream<DiscoveredDevice>.empty();
    debugPrint('Orion: scanning for ${type.name} on ${profile.name} profile');
    return _backend.scan(profile: profile).map((BleDevice device) {
      // A driver staring at an empty picker has no way to tell "nothing is in
      // range" from "filtered out". This is where that shows up.
      debugPrint(
        'Orion: discovered "${device.name}" (${device.id}, '
        '${device.rssi} dBm, services: ${device.serviceUuids})',
      );
      return DiscoveredDevice(
        platformId: device.id,
        name: device.name,
        rssi: device.rssi,
        type: type,
      );
    });
  }

  @override
  Future<Result<VerifiedDevice>> verify(DiscoveredDevice device) async {
    final List<DeviceProfile> profiles = _profilesFor(device.type);
    if (profiles.isEmpty) {
      return const Err<VerifiedDevice>(
        BluetoothFailure(BluetoothFailureReason.unsupported),
      );
    }

    debugPrint(
      'Orion: verifying ${device.type.name} "${device.name}" '
      '(${device.platformId}, ${device.rssi} dBm)',
    );
    _setLink(device.platformId, DeviceLinkState.connecting);
    try {
      final BleConnection connection = await _openLink(
        device.platformId,
        profiles,
      );
      if (device.type == ApiDeviceType.veepeak) {
        await _confirmAdapter(connection, device.name);
      }

      final (String hardwareId, DeviceIdentitySource source) = _resolveIdentity(
        device,
      );

      _advertisedNames[hardwareId] = device.name;
      await _adopt(hardwareId, connection, device.type);
      _platformIds[hardwareId] = device.platformId;
      // An adapter's two ids are the same on iOS, where removing this entry
      // would erase the link [_adopt] just reported.
      if (device.platformId != hardwareId) _links.remove(device.platformId);
      _publish();

      return Ok<VerifiedDevice>(
        VerifiedDevice(
          platformId: device.platformId,
          hardwareId: hardwareId,
          name: device.displayName,
          type: device.type,
          identitySource: source,
        ),
      );
    } on BleException catch (error, stackTrace) {
      // The message carries the device's actual GATT dump when the profile is
      // what failed, which is the one thing that says *why* a pairing that
      // should work did not. It never reaches the screen — the user-facing
      // copy is deliberately plain — so this is the only place it survives.
      debugPrint('Orion: verify failed for ${device.platformId}: $error');
      _setLink(device.platformId, DeviceLinkState.disconnected);
      _links.remove(device.platformId);
      _publish();
      if (_isDauntless(device.name) && error is BlePairingRequiredException) {
        return Err<VerifiedDevice>(
          AdapterPairingRequiredFailure(
            device.displayName,
            cause: error,
            stackTrace: stackTrace,
          ),
        );
      }
      if (device.type == ApiDeviceType.veepeak &&
          error is BleProfileException) {
        return Err<VerifiedDevice>(
          NotAnObdAdapterFailure(
            device.displayName,
            cause: error,
            stackTrace: stackTrace,
          ),
        );
      }
      return Err<VerifiedDevice>(_toFailure(error, stackTrace: stackTrace));
    } catch (error, stackTrace) {
      // Not a BleException at all, which is the case that reaches a driver as
      // the bare "an unexpected error occurred" — so the stack is the only
      // evidence there will ever be.
      debugPrint(
        'Orion: verify threw a non-BLE error for '
        '${device.platformId}: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      _setLink(device.platformId, DeviceLinkState.disconnected);
      _links.remove(device.platformId);
      _publish();
      return Err<VerifiedDevice>(
        BluetoothFailure(
          BluetoothFailureReason.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<Result<void>> connect(String hardwareId, ApiDeviceType type) async {
    if (_profilesFor(type).isEmpty) {
      return const Err<void>(
        BluetoothFailure(BluetoothFailureReason.unsupported),
      );
    }

    try {
      final BleConnection? connection = await _standbyFor(hardwareId, type);
      if (connection == null) {
        return const Err<void>(
          BluetoothFailure(BluetoothFailureReason.deviceNotFound),
        );
      }
      return const Ok<void>(null);
    } on BleException catch (error, stackTrace) {
      debugPrint('Orion: connect failed for $hardwareId: $error');
      return Err<void>(_toFailure(error, stackTrace: stackTrace));
    } catch (error, stackTrace) {
      debugPrint(
        'Orion: connect threw a non-BLE error for $hardwareId: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      return Err<void>(
        BluetoothFailure(
          BluetoothFailureReason.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  /// The standby link to [hardwareId], opening one if there is none.
  ///
  /// **The single way a link is opened**, so everything that reaches for a
  /// device — the reconnect sweep, a driver's tap, a session's engine data —
  /// ends up sharing one connection rather than racing for a peripheral that
  /// only grants one central. Returns null when a scan completed and nothing
  /// answered to that identifier; throws whatever the radio threw otherwise.
  ///
  /// Registers what it opens in [_connections] with the usual watchers, so a
  /// caller becomes a *user* of the standby link rather than the owner of a
  /// second one.
  Future<BleConnection?> _standbyFor(
    String hardwareId,
    ApiDeviceType type,
  ) async {
    if (_profilesFor(type).isEmpty) return null;

    // Already holding one. Handing it back rather than reconnecting keeps a
    // launch-time sweep from tearing down a link that is already working —
    // but only when it actually still is. A link the radio dropped without
    // [_watchLink] catching it in time (a real risk across the sign-out/
    // sign-in transition, since the singleton this class lives on is never
    // torn down or reset then) must not be reported as live.
    final BleConnection? existing = _connections[hardwareId];
    if (existing != null &&
        existing.currentState == BleConnectionState.connected) {
      return existing;
    }

    // Someone else is already reaching this device — the reconnect sweep and
    // a session's telemetry request both ask for the same RaceBox at launch.
    // Join their attempt rather than starting a second scan+connect: the
    // discovery lock only serialises the *scanning*, the peripheral still
    // only grants one central, and the loser of two live connects would come
    // back "not found" and never try again — which is how the lap timer's
    // readiness tile stayed on "Acquiring" forever even though the devices
    // screen, riding the winning attempt, showed a live signal. See
    // [_openGpsDevice] for the other side of this.
    final Future<void>? inFlight = _connecting[hardwareId];
    if (inFlight != null) {
      await inFlight;
      final BleConnection? standby = _connections[hardwareId];
      if (standby != null &&
          standby.currentState == BleConnectionState.connected) {
        return standby;
      }
      // Whoever we waited on did not leave a usable link. _connecting is
      // clear now, so the registration below claims it rather than joining
      // an attempt that has already finished.
    }

    final Completer<void> done = Completer<void>();
    _connecting[hardwareId] = done.future;
    try {
      // Dead, but still registered. Letting go of it properly matters: an
      // entry dropped without a disconnect leaves the platform holding the
      // peripheral against the connect that is about to follow.
      if (_connections.containsKey(hardwareId)) {
        await _releaseStandby(hardwareId);
      }

      _setLink(hardwareId, DeviceLinkState.connecting);
      final BleConnection? connection;
      try {
        connection = await _reach(hardwareId, type);
        if (connection != null) await _adopt(hardwareId, connection, type);
      } catch (_) {
        _clearLink(hardwareId);
        rethrow;
      }
      if (connection == null) {
        _clearLink(hardwareId);
        return null;
      }
      return connection;
    } finally {
      if (identical(_connecting[hardwareId], done.future)) {
        _connecting.remove(hardwareId);
      }
      done.complete();
    }
  }

  /// Makes [connection] the standby link to [hardwareId], with its watchers.
  ///
  /// A GPS device is reported connected only once its decoder has started: a
  /// Dragy that will not answer its handshake sends nothing, and an open radio
  /// link alone would show it as working. Closes the link if that fails.
  Future<void> _adopt(
    String hardwareId,
    BleConnection connection,
    ApiDeviceType type,
  ) async {
    if (type.isGps) {
      try {
        await _startGps(hardwareId, connection, type);
      } catch (_) {
        await connection.disconnect();
        rethrow;
      }
    }
    _connections[hardwareId] = connection;
    _linkedAt[hardwareId] = DateTime.now();
    _setLink(hardwareId, DeviceLinkState.connected);
    _watchLink(hardwareId, connection);
    unawaited(_readDeviceInformation(hardwareId, connection, type));
    if (type == ApiDeviceType.veepeak) {
      unawaited(_warmObd(hardwareId, connection));
    }
  }

  /// Sets the adapter up as soon as it links, so that a driver does not wait
  /// at the start line for it. A poll that arrives meanwhile joins this setup.
  Future<void> _warmObd(String hardwareId, BleConnection connection) async {
    try {
      await _obdSession(hardwareId, connection);
    } catch (error) {
      // The next poll tries again, and reports its own failure.
      debugPrint('Orion: could not set up the OBD adapter early: $error');
      _setCarAnswers(hardwareId, false);
    }
  }

  @override
  Stream<Map<String, bool>> carAnswers() async* {
    yield currentCarAnswers;
    yield* _carAnswerStates.stream;
  }

  @override
  Map<String, bool> get currentCarAnswers =>
      Map<String, bool>.unmodifiable(_carAnswers);

  @override
  Future<void> checkCar(String hardwareId) async {
    final BleConnection? connection = _connections[hardwareId];
    if (connection == null) return;
    final _ObdSession? session = _obdSessions[hardwareId];
    if (session == null) return _warmObd(hardwareId, connection);
    if (session.setup != null || session.polls > 0 || session.checking) return;
    session.checking = true;
    try {
      await _askCar(hardwareId, session.client);
    } catch (error) {
      debugPrint('Orion: could not ask the car: $error');
      await _closeObdSession(hardwareId, session);
      _setCarAnswers(hardwareId, false);
    } finally {
      session.checking = false;
    }
  }

  /// Asks which PIDs the car supports, which every car answers.
  Future<void> _askCar(String hardwareId, Elm327Client client) async {
    bool answers = false;
    try {
      final String reply = await client.sendRawCommand('0100');
      answers = reply.replaceAll(' ', '').contains('4100');
    } on Elm327Exception {
      // The car is off.
    }
    _setCarAnswers(hardwareId, answers);
  }

  void _setCarAnswers(String hardwareId, bool answers) {
    // A reply can land after its link has gone.
    if (_links[hardwareId] != DeviceLinkState.connected) return;
    if (_carAnswers[hardwareId] == answers) return;
    _carAnswers[hardwareId] = answers;
    _publishCarAnswers();
  }

  void _publishCarAnswers() {
    if (_carAnswerStates.isClosed) return;
    _carAnswerStates.add(currentCarAnswers);
  }

  /// Opens a link to a paired device, or returns null when a scan finds
  /// nothing answering to it.
  ///
  /// A device already held this run is asked for directly. iOS gives an app in
  /// the background no results for a scan like ours, so with the phone locked
  /// that is the only way back to a link that dropped. Anything else is
  /// scanned for: a platform id is not stable on iOS between installs, so it
  /// is never remembered for longer than the run.
  Future<BleConnection?> _reach(String hardwareId, ApiDeviceType type) async {
    final List<DeviceProfile> profiles = _profilesFor(type);
    final String? known = _platformIds[hardwareId];
    if (known != null) {
      try {
        return await _openLink(known, profiles);
      } catch (error) {
        debugPrint(
          'Orion: could not reopen $hardwareId, scanning for it: $error',
        );
      }
    }

    final BleDevice? found = await _findPaired(hardwareId, type);
    if (found == null) {
      debugPrint(
        'Orion: no ${type.name} answering to $hardwareId after a '
        '${_scanTimeout.inSeconds}s scan',
      );
      return null;
    }
    final BleConnection connection = await _openLink(found.id, profiles);
    _platformIds[hardwareId] = found.id;
    _advertisedNames[hardwareId] = found.name;
    return connection;
  }

  /// Opens a link on the first of [profiles] the device turns out to carry.
  ///
  /// A family has more than one because BLE adapters bridge their serial port
  /// over different services, and only connecting shows which.
  Future<BleConnection> _openLink(
    String platformId,
    List<DeviceProfile> profiles,
  ) async {
    for (final DeviceProfile profile in profiles) {
      try {
        return await _openProfile(platformId, profile);
      } on BleProfileException catch (error) {
        if (profile == profiles.last) rethrow;
        debugPrint('Orion: $platformId is not on ${profile.name}: $error');
      }
    }
    throw StateError('No profile to open $platformId with');
  }

  /// Opens one link, and **gives up rather than waiting forever.**
  ///
  /// `ble_core` bounds only the connection itself. Everything after it —
  /// the MTU request, service discovery, enabling notifications — is
  /// unbounded, and any of the three can stall indefinitely on a peripheral
  /// that accepted the link and then stopped answering. That is not
  /// theoretical: it is what left a RaceBox reading "Connecting" for the rest
  /// of the afternoon. The card was the least of it — [_connecting] never
  /// completed either, so every later attempt joined the hang instead of
  /// starting a fresh one, and the device could not be reached again without
  /// restarting the app.
  Future<BleConnection> _openProfile(
    String platformId,
    DeviceProfile profile,
  ) async {
    final Future<BleConnection> opening = _backend.connect(platformId, profile);
    try {
      return await opening.timeout(_connectTimeout);
    } on TimeoutException {
      // `timeout` abandons the wait, not the work. A link that lands after we
      // stopped waiting would sit open with nobody holding it — and hold the
      // peripheral against the next attempt, which is the one failure this
      // whole method exists to avoid.
      unawaited(
        opening.then(
          (BleConnection late) => late.disconnect(),
          onError: (_) {},
        ),
      );
      throw BleTimeoutException(
        'Timed out opening a link to $platformId after '
        '${_connectTimeout.inMilliseconds}ms',
      );
    }
  }

  @override
  Stream<PositionFix> gpsFixes(String hardwareId, ApiDeviceType type) {
    final SharedDeviceFeed<PositionFix> feed = _gpsFeeds.putIfAbsent(
      hardwareId,
      () => SharedDeviceFeed<PositionFix>(
        open: () => _openGpsDevice(hardwareId, type),
        onClosed: () {
          debugPrint('Orion: GPS feed closed for $hardwareId');
          _gpsFeeds.remove(hardwareId);
          // A link this feed borrowed from standby is still standby's link —
          // closing the feed must not report the device as gone out from
          // under the watchers that are still running on it.
          if (_feedOwnedLinks.remove(hardwareId)) {
            // The platform handle stays: it is how [_reach] gets this device
            // back without a scan.
            _links.remove(hardwareId);
            _publish();
          }
        },
      ),
    );
    return feed.attach();
  }

  /// Hands the feed a GPS link, reusing standby's connection when one is
  /// already open rather than dropping it for a fresh scan+connect.
  ///
  /// The peripheral only refuses a *second* central, never a second listener
  /// on the one it already granted — so a live standby link (from [connect]
  /// or [verify]) is exactly as good a source of position fixes as one this
  /// method would open itself. Tearing it down anyway was the bug: a driver
  /// standing on the GPS screen watching a connected card would see it
  /// flicker through disconnected and connecting the instant anything else —
  /// the lap timer's readiness preview, in particular — asked for fixes.
  ///
  /// When there is no standby *yet* — [connect]'s own reconnect sweep is
  /// still scanning — this waits for it rather than racing a second scan of
  /// its own. See the note on [_connecting] in [connect].
  Future<SharedFeedLink<PositionFix>> _openGpsDevice(
    String hardwareId,
    ApiDeviceType type,
  ) async {
    final BleConnection? standby = _connections[hardwareId];
    if (standby != null &&
        standby.currentState == BleConnectionState.connected) {
      return _shareStandbyLink(hardwareId);
    }

    final Future<void>? inFlight = _connecting[hardwareId];
    if (inFlight != null) {
      await inFlight;
      final BleConnection? standbyAfter = _connections[hardwareId];
      if (standbyAfter != null &&
          standbyAfter.currentState == BleConnectionState.connected) {
        return _shareStandbyLink(hardwareId);
      }
    }

    return _openFreshGpsLink(hardwareId, type);
  }

  /// Fixes off a link [connect]/[verify] already opened, without touching it.
  SharedFeedLink<PositionFix> _shareStandbyLink(String hardwareId) {
    _feedOwnedLinks.remove(hardwareId);
    return SharedFeedLink<PositionFix>(
      data: _fixesOf(hardwareId),
      // Standby owns this connection; the feed closing must not disconnect
      // it out from under [connect]/[verify]'s own watchers.
      dispose: () async {},
    );
  }

  /// Positions the receiver vouches for. Recording one it has disowned would
  /// put the car somewhere it never was. Ends when the link goes.
  Stream<PositionFix> _fixesOf(String hardwareId) =>
      _gpsLinks[hardwareId]?.client.data
          .where((GnssReading reading) => reading.hasValidPosition)
          .map(_toPositionFix) ??
      const Stream<PositionFix>.empty();

  /// Scans for the device and opens the link outright, for when there is no
  /// standby connection to ride — cold launch straight into the lap timer, or
  /// a device this app has never connected to yet.
  ///
  /// Registers in [_connections] and its watchers through [_adopt]
  /// exactly as [connect] does, so this becomes the standby the instant it
  /// opens rather than a link only this feed knows about.
  ///
  /// **That registration is not optional.** [connect] only recognises a
  /// RaceBox someone else is *currently* reaching — via [_connecting] — never
  /// one that finished settling earlier. A driver who opened the lap timer
  /// before ever visiting the GPS screen connected exactly that way, and
  /// once it did, the next reconnect sweep or a tap on "Connect" found
  /// nothing in [_connections], saw no in-flight attempt to join, and scanned
  /// for the same peripheral again — a second, competing connection that won
  /// the one notification stream a RaceBox hands out and left this one
  /// hearing nothing further. The readiness tile then held whatever fix had
  /// already decoded, forever: the exact "±1 m, 16 satellites" a receiver
  /// reports for a good fix acquired standing still, frozen rather than
  /// tracking, while the GPS screen — on the connection that won —
  /// looked perfectly live.
  ///
  /// Registers itself in [_connecting] for the duration, as the first thing
  /// it does — see the note on that field in [connect] — so a reconnect
  /// sweep arriving moments later joins this attempt instead of racing it.
  Future<SharedFeedLink<PositionFix>> _openFreshGpsLink(
    String hardwareId,
    ApiDeviceType type,
  ) async {
    final Completer<void> done = Completer<void>();
    _connecting[hardwareId] = done.future;
    try {
      // Whatever is in [_connections] here is not a live standby link —
      // [_openGpsDevice] already checked, both before asking and again after
      // waiting out anyone else already reaching this device — so this can
      // only be a stale entry the link watcher hasn't caught up on yet. Clear
      // it rather than leaving it to shadow the connection this method is
      // about to open.
      await _releaseStandby(hardwareId);

      // Connecting from the first moment rather than once discovery is done.
      // The scan window is twelve seconds, and a card reading "not
      // connected" for twelve seconds while the app is actively looking is
      // simply wrong.
      _setLink(hardwareId, DeviceLinkState.connecting);

      final BleConnection? connection;
      try {
        connection = await _reach(hardwareId, type);
        if (connection != null) await _adopt(hardwareId, connection, type);
      } catch (_) {
        _clearLink(hardwareId);
        rethrow;
      }
      if (connection == null) {
        _clearLink(hardwareId);
        throw const BluetoothFailure(BluetoothFailureReason.deviceNotFound);
      }
      _feedOwnedLinks.add(hardwareId);

      return SharedFeedLink<PositionFix>(
        data: _fixesOf(hardwareId),
        // The same teardown a standby link gets on disconnect — this
        // connection now is one, so [connect]'s next caller must see it go
        // rather than find a dead entry still shadowing a fresh scan.
        dispose: () => _dropStandby(hardwareId),
      );
    } finally {
      if (identical(_connecting[hardwareId], done.future)) {
        _connecting.remove(hardwareId);
      }
      done.complete();
    }
  }

  /// Starts the one decoder this link gets, over the connection already held.
  ///
  /// Always `.over`: the constructor that takes a backend opens a second link
  /// to a peripheral that only grants one.
  Future<void> _startGps(
    String hardwareId,
    BleConnection connection,
    ApiDeviceType type,
  ) async {
    // The last link's satellite count says nothing about this one.
    if (_gpsSignals.remove(hardwareId) != null && !_gpsSignalStates.isClosed) {
      _gpsSignalStates.add(currentGpsSignals);
    }
    final DragyClient? dragy = type == ApiDeviceType.dragy
        ? DragyClient.over(connection)
        : null;
    final _GpsLink link = _GpsLink(dragy ?? RaceBoxClient.over(connection));
    link.readings = link.client.data.listen(
      (GnssReading reading) => _recordReading(hardwareId, link, reading),
    );
    try {
      await link.client.connect().timeout(_connectTimeout);
    } on TimeoutException {
      await link.close();
      throw BleTimeoutException('$hardwareId did not answer its handshake');
    } catch (_) {
      await link.close();
      rethrow;
    }
    _gpsLinks[hardwareId] = link;

    // A Dragy's charge is not in its stream, so it has to be asked.
    if (dragy != null) {
      unawaited(_readDragyBattery(hardwareId, dragy));
      link.batteryPoll = Timer.periodic(
        _dragyBatteryInterval,
        (_) => unawaited(_readDragyBattery(hardwareId, dragy)),
      );
    }
  }

  static const Duration _dragyBatteryInterval = Duration(minutes: 1);

  Future<void> _readDragyBattery(String hardwareId, DragyClient dragy) async {
    try {
      final int? percent = await dragy.readBattery();
      if (percent == null) return;
      // It publishes a level and nothing about a cable.
      _setBattery(
        hardwareId,
        DeviceBattery(percent: percent, isCharging: false),
      );
    } catch (error) {
      // Nothing depends on this, and a dropped link reports itself.
      debugPrint('Orion: could not read the charge of $hardwareId: $error');
    }
  }

  /// Folds one packet into battery and GPS-signal state.
  ///
  /// Runs whether or not the packet carries a usable position: a driver under
  /// a pit awning gets no fix and still deserves to know the battery is at 8%.
  void _recordReading(String hardwareId, _GpsLink link, GnssReading reading) {
    if (reading is RaceBoxData && _reportsCharge(hardwareId)) {
      _setBattery(hardwareId, _toBattery(reading));
    }
    _setGpsSignal(hardwareId, toGpsSignal(reading));
    // Logged when it changes rather than twenty-five times a second.
    if (link.positionValid == reading.hasValidPosition) return;
    link.positionValid = reading.hasValidPosition;
    debugPrint(
      'Orion: $hardwareId position '
      '${reading.hasValidPosition ? 'valid' : 'not valid'} '
      '(${reading.fixStatus.name}, ${reading.satellites} satellites, '
      '±${reading.horizontalAccuracyM.toStringAsFixed(1)} m, '
      'device clock ${reading.timestampUtc?.toIso8601String()})',
    );
  }

  /// A Micro has no battery: it sends its supply voltage in the byte a Mini
  /// uses for charge, which would read as "121%".
  bool _reportsCharge(String hardwareId) =>
      !(_advertisedNames[hardwareId] ?? '').toLowerCase().contains('micro');

  @override
  List<ObdChannel> get standardObdChannels => <ObdChannel>[
    for (final PidDefinition definition in PidDefinition.standardCatalogue)
      _toChannel(definition),
  ];

  @override
  List<ObdChannelGroup> get vehicleObdChannels {
    // Keyed by name because cars on one platform share a PID set: the GR86 and
    // the BRZ are two profiles and one section.
    final Map<String, List<PidDefinition>> platforms =
        <String, List<PidDefinition>>{
          for (final VehicleProfile profile in <VehicleProfile>[
            ...toyotaProfiles,
            ...subaruProfiles,
          ])
            if (profile.pidDefinitions.isNotEmpty)
              profile.pidSet.name: profile.pidDefinitions,
        };
    return <ObdChannelGroup>[
      for (final MapEntry<String, List<PidDefinition>> platform
          in platforms.entries)
        ObdChannelGroup(
          name: platform.key,
          channels: <ObdChannel>[
            for (final PidDefinition definition in platform.value)
              _toChannel(definition),
          ],
        ),
    ];
  }

  @override
  Stream<ObdSnapshot> obdReadings(
    String hardwareId,
    List<ObdChannel> channels,
  ) {
    // A generator only notices a cancel at its next `yield`, and a car that is
    // switched off never gives it one, so the poller is stopped directly.
    final _ObdStop stop = _ObdStop();
    late final StreamSubscription<ObdSnapshot> polling;
    late final StreamController<ObdSnapshot> readings;
    readings = StreamController<ObdSnapshot>(
      sync: true,
      onListen: () => polling = _pollObd(hardwareId, channels, stop).listen(
        readings.add,
        onError: readings.addError,
        onDone: readings.close,
      ),
      onPause: () => polling.pause(),
      onResume: () => polling.resume(),
      onCancel: () {
        stop();
        return polling.cancel();
      },
    );
    return readings.stream;
  }

  Stream<ObdSnapshot> _pollObd(
    String hardwareId,
    List<ObdChannel> channels,
    _ObdStop stop,
  ) async* {
    if (channels.isEmpty) return;

    debugPrint(
      'Orion: OBD poll wanted, app link '
      '${_links[hardwareId]?.name ?? 'none'}, Bluetooth '
      '${_connections[hardwareId]?.currentState.name ?? 'none'}',
    );
    _ObdSession? session;
    PidPoller? poller;
    int readings = 0;
    try {
      // The standby link, kept rather than replaced.
      //
      // This used to drop the link and scan for the adapter all over again,
      // which is the same mistake [_openGpsDevice] documents on the other side
      // of the class — and worse here, because the connection it opened was
      // never registered as the standby. So pressing Start disconnected the
      // adapter on screen, and ending the session disconnected it for good:
      // nothing was left in [_connections] for a later [connect] to find, and
      // the reconnect sweep runs once, at launch. The card read "Not
      // connected" until the app was restarted.
      //
      // The adapter's setup is kept with the link, in [_obdSession].
      final BleConnection? connection = await _standbyFor(
        hardwareId,
        ApiDeviceType.veepeak,
      );
      if (connection == null) {
        throw const BluetoothFailure(BluetoothFailureReason.deviceNotFound);
      }

      session = await _obdSession(hardwareId, connection);
      if (stop.requested) return;
      debugPrint('Orion: OBD adapter ready, polling ${channels.length}');

      poller = PidPoller(
        client: session.client,
        definitions: <PidDefinition>[
          for (final ObdChannel channel in channels) _toDefinition(channel),
        ],
      );
      stop.poller = poller;
      session.polls++;

      final Map<String, double> values = <String, double>{};
      int skippedCount = 0;
      await for (final ObdReading reading in poller.readings()) {
        readings++;
        _setCarAnswers(hardwareId, true);
        values[reading.name] = reading.value.toDouble();
        final List<String> retired = <String>[
          for (final PidDefinition pid in poller.retired) pid.name,
        ];
        final List<String> skipped = <String>[
          for (final PidDefinition pid in poller.skipped) pid.name,
        ];
        if (skipped.length != skippedCount) {
          skippedCount = skipped.length;
          debugPrint(
            'Orion: OBD reads one channel per request, '
            'skipping ${skipped.join(', ')}',
          );
        }
        // Nothing reads these again, so their last value would be repeated on
        // every later sample as if it were current.
        retired.forEach(values.remove);
        skipped.forEach(values.remove);
        yield ObdSnapshot(
          values: Map<String, double>.unmodifiable(
            withDerivedChannels(
              values,
              torqueExpected: expectsTorque(
                channels.map((ObdChannel c) => c.name),
                <String>[...retired, ...skipped],
              ),
            ),
          ),
          at: reading.at,
          retired: retired,
          skipped: skipped,
        );
      }
      if (stop.requested) return;
      // The poller drops a channel after a few refusals and ends once none are
      // left. When that happens before any answer, no snapshot carries the
      // names out, so this line is the only account of it.
      debugPrint(
        'Orion: OBD polling ended, every channel refused: '
        '${poller.retired.map((PidDefinition pid) => pid.name).join(', ')}',
      );
      // The car may be off, or the adapter lost its settings. Not when someone
      // else is polling: then it was only these channels that were refused.
      if (session.polls == 1) session.needsSetup = true;
      _setCarAnswers(hardwareId, false);
    } catch (error) {
      debugPrint('Orion: OBD poll failed: $error');
      // A command that was never answered leaves the client waiting for it, so
      // the next poll needs a new one.
      if (session != null) await _closeObdSession(hardwareId, session);
      // Nobody is left to hear why.
      if (stop.requested) return;
      _setCarAnswers(hardwareId, false);
      rethrow;
    } finally {
      // The link and the adapter's setup both stay, so the next poll starts
      // where this one stopped.
      if (poller != null) {
        poller.stop();
        session?.polls--;
        debugPrint(
          'Orion: OBD poll ended after $readings readings, '
          'last reply ${_ago(session?.transport.lastReply)}',
        );
      }
    }
  }

  /// The set-up conversation with the adapter on [connection].
  ///
  /// Shared because setting up again is what a driver waits for: it resets the
  /// adapter, which then takes about five seconds to find the car's protocol.
  /// Two clients on one link also cut each other's commands off.
  Future<_ObdSession> _obdSession(
    String hardwareId,
    BleConnection connection,
  ) async {
    _ObdSession? session = _obdSessions[hardwareId];
    if (session != null && !identical(session.connection, connection)) {
      await _closeObdSession(hardwareId, session);
      session = _obdSessions[hardwareId];
    }
    session ??= _obdSessions[hardwareId] = _ObdSession(
      connection,
      replyTimeout: _obdInitTimeout,
    );
    session.transport.restartLog();
    try {
      await (session.setup ??= _setUpObd(
        hardwareId,
        session,
      ).whenComplete(() => session!.setup = null));
    } catch (_) {
      await _closeObdSession(hardwareId, session);
      rethrow;
    }
    return session;
  }

  Future<void> _setUpObd(String hardwareId, _ObdSession session) async {
    if (!session.needsSetup && await _keptSettings(session.client)) {
      debugPrint('Orion: OBD adapter already set up');
      return;
    }
    // "The radio link is open" and "the adapter session is configured" are
    // different facts, and only the second is this call. Bounded, because
    // an adapter that answers the connect and then goes quiet leaves
    // `sendRaw` waiting on a `>` prompt that is never coming — and the
    // vehicle tile would read "Connecting" for the rest of the session.
    await session.client.connect().timeout(_obdInitTimeout);
    if (_isDauntless(_advertisedNames[hardwareId])) {
      await startDauntlessSession(session.client);
    }
    // The adapter finds the car's protocol on its first request, which takes
    // seconds. One request here gets that over with.
    await _askCar(hardwareId, session.client);
    session.needsSetup = false;
  }

  /// Whether the adapter still has the settings it was given.
  ///
  /// Starting the engine can dip the voltage enough to restart an adapter
  /// without dropping the link. One that restarted repeats each command back.
  Future<bool> _keptSettings(Elm327Client client) async {
    try {
      return !(await client.sendRawCommand('ATI')).contains('ATI');
    } on Elm327Exception {
      return false;
    }
  }

  /// Ends [session], or whichever one [hardwareId] has. The link is not
  /// touched.
  Future<void> _closeObdSession(
    String hardwareId, [
    _ObdSession? session,
  ]) async {
    final _ObdSession? closing = session ?? _obdSessions[hardwareId];
    if (closing == null) return;
    if (identical(_obdSessions[hardwareId], closing)) {
      _obdSessions.remove(hardwareId);
    }
    await closing.client.dispose();
  }

  /// Proves the device on [connection] speaks ELM327, by getting any reply.
  ///
  /// A name and a serial-port service prove nothing: half the modules in a
  /// paddock have both. `ATI` only asks the adapter who it is.
  ///
  /// A DauntlessOBD is known by its name and ignores everything until the
  /// phone is paired with it, so its silence means that instead. It also gets
  /// longer, because the driver may be reading the phone's pairing prompt.
  Future<void> _confirmAdapter(BleConnection connection, String name) async {
    final bool dauntless = _isDauntless(name);
    final Duration limit = dauntless ? _obdInitTimeout : _adapterReplyTimeout;
    final Elm327Client obd = Elm327Client(
      _ElmTransport(connection, replyTimeout: limit),
    );
    try {
      await obd.sendRawCommand('ATI').timeout(limit);
    } on Elm327Exception {
      // It refused the command, which only an ELM327 would.
    } on TimeoutException {
      await connection.disconnect();
      final String message =
          '${connection.deviceId} did not answer an ELM327 command';
      throw dauntless
          ? BlePairingRequiredException(message)
          : BleProfileException(message);
    } catch (_) {
      await connection.disconnect();
      rethrow;
    } finally {
      await obd.dispose();
    }
  }

  static bool _isDauntless(String? advertisedName) =>
      advertisedName != null && dauntlessSerialFrom(advertisedName) != null;

  /// Whether [device] is the peripheral recorded under [hardwareId].
  ///
  /// One matcher per family, used by the standby connect and by both recording
  /// streams. A second copy of this rule is how standby comes to hold a link to
  /// a device a session then reports it cannot find.
  static bool _matches(
    BleDevice device,
    String hardwareId,
    ApiDeviceType type,
  ) {
    final String? reported = _deviceReportedId(device.name, type);
    if (reported == hardwareId) return true;
    // A GPS device is only ever recorded under what it reports. An adapter
    // usually publishes nothing unique, and a DauntlessOBD paired before the
    // app knew its serial is recorded under its platform id too.
    if (reported != null && type.isGps) return false;
    return device.id.toUpperCase() == hardwareId.toUpperCase();
  }

  Future<BleDevice?> _findPaired(String hardwareId, ApiDeviceType type) =>
      _find(
        // Unfiltered for an adapter: it is matched by id, and one paired from
        // the full list has a name the filter would hide.
        type.isGps ? _profilesFor(type).first : null,
        (BleDevice device) => _matches(device, hardwareId, type),
      );

  /// Drops a standby link so a recording stream can open its own.
  ///
  /// Only ever releases a link *this class* holds in [_connections]. The
  /// recording streams keep their client to themselves, so this can never tear
  /// down the session that called it.
  Future<void> _releaseStandby(String hardwareId) async {
    if (!_connections.containsKey(hardwareId)) return;
    await _linkWatchers.remove(hardwareId)?.cancel();
    await _gpsLinks.remove(hardwareId)?.close();
    await _closeObdSession(hardwareId);
    await _connections.remove(hardwareId)?.disconnect();
    // The link map is deliberately left alone: every caller sets `connecting`
    // in the next statement, and publishing `disconnected` in between would
    // flicker the card for no reason.
  }

  /// [_releaseStandby], plus reporting the device as gone.
  ///
  /// The difference is whether the caller has something better to say next.
  /// [_openFreshGpsLink] releases a stale entry and sets `connecting` on
  /// the following line; a feed letting go of the link it opened has nothing
  /// further to say, and leaving `connected` behind is a card claiming a link
  /// nobody holds.
  Future<void> _dropStandby(String hardwareId) async {
    await _releaseStandby(hardwareId);
    _feedOwnedLinks.remove(hardwareId);
    _clearLink(hardwareId);
  }

  void _clearLink(String hardwareId) {
    if (_links.remove(hardwareId) != null) {
      debugPrint('Orion: link $hardwareId cleared');
    }
    _publish();
  }

  /// Discovers one device matching [profile] and [matches], or null.
  ///
  /// **Serialised, and that is the point.** `FlutterBluePlus.startScan` is a
  /// process-wide singleton and the backend stops the scan when its stream
  /// closes, so two discoveries running at once cancel each other. A session
  /// with both a RaceBox and an adapter paired starts exactly that way, so the
  /// two take turns rather than fighting.
  Future<BleDevice?> _find(
    DeviceProfile? profile,
    bool Function(BleDevice) matches,
  ) {
    final Future<BleDevice?> attempt = _discoveryLock.then((_) async {
      int heard = 0;
      try {
        await for (final BleDevice device in _backend.scan(
          profile: profile,
          timeout: _scanTimeout,
        )) {
          heard++;
          if (!matches(device)) continue;
          debugPrint('Orion: found ${device.name} at ${device.rssi} dBm');
          return device;
        }
      } on BleException catch (error) {
        debugPrint(
          'Orion: scan for ${profile?.name ?? 'a paired device'} failed: $error',
        );
        return null;
      }
      // None at all is the phone's Bluetooth, not the one device.
      debugPrint('Orion: scan ended, heard $heard other devices');
      return null;
    });
    // Chained regardless of outcome, so one failed discovery cannot wedge
    // every later one behind it.
    _discoveryLock = attempt.then((_) {}, onError: (_) {});
    return attempt;
  }

  Future<void> _discoveryLock = Future<void>.value();

  /// Long enough for a device that is powered on but was advertising slowly,
  /// short enough that a driver who left it at home is not held at the start
  /// line indefinitely.
  static const Duration _scanTimeout = Duration(seconds: 12);

  static ObdChannel _toChannel(PidDefinition definition) => ObdChannel(
    name: definition.name,
    unit: definition.unit,
    mode: definition.mode,
    pidHex: formatPidHex(definition.pidBytes),
    byteCount: definition.byteCount,
    signed: definition.signed,
    scale: definition.scale,
    offset: definition.offset,
    header: definition.header,
    minInterval: definition.minInterval,
    isStandard: true,
    sharedOnly: definition.sharedOnly,
    alternatePidHex: switch (definition.alternatePidBytes) {
      final List<int> bytes => formatPidHex(bytes),
      null => null,
    },
  );

  static PidDefinition _toDefinition(ObdChannel channel) => PidDefinition(
    name: channel.name,
    unit: channel.unit,
    mode: channel.mode,
    pidBytes: parsePidHex(channel.pidHex),
    byteCount: channel.byteCount,
    signed: channel.signed,
    scale: channel.scale,
    offset: channel.offset,
    header: channel.header,
    minInterval: channel.minInterval,
    sharedOnly: channel.sharedOnly,
    alternatePidBytes: switch (channel.alternatePidHex) {
      final String hex => parsePidHex(hex),
      null => null,
    },
  );

  static PositionFix _toPositionFix(GnssReading reading) {
    return PositionFix(
      position: GeoPoint(
        latitude: reading.latitude,
        longitude: reading.longitude,
      ),
      // The device's clock, not the phone's. It is GNSS-disciplined, and it
      // is what makes the samples evenly spaced rather than jittered by
      // however long the BLE stack sat on a notification.
      timestamp: reading.timestampUtc ?? DateTime.now().toUtc(),
      accuracyM: reading.horizontalAccuracyM,
      // MSL rather than WGS: it is the figure that matches a map, and the one
      // an exported data file is expected to carry.
      altitudeM: reading.mslAltitudeM,
      speedMph: reading.speedMph,
      heading: reading.headingDegrees,
      // A Dragy streams no accelerometer, so its load is derived from position
      // like the phone's.
      acceleration: reading is RaceBoxData
          ? MeasuredAcceleration(
              longitudinalG: reading.gForceX,
              lateralG: reading.gForceY,
              verticalG: reading.gForceZ,
            )
          : null,
      satellites: reading.satellites,
    );
  }

  @override
  Future<void> disconnect(String hardwareId) async {
    await _gpsFeeds.remove(hardwareId)?.close();
    await _linkWatchers.remove(hardwareId)?.cancel();
    await _gpsLinks.remove(hardwareId)?.close();
    await _closeObdSession(hardwareId);
    await _connections.remove(hardwareId)?.disconnect();
    _platformIds.remove(hardwareId);
    _links.remove(hardwareId);
    // The last battery reading deliberately stays. It was true when the link
    // was up and it is still the most recent thing the device said about
    // itself; blanking it on disconnect would hide exactly the reading a
    // driver needs when a RaceBox stops answering because it went flat. The
    // device information stays for a stronger reason still: it was never a
    // reading in the first place.
    _publish();
  }

  @override
  Future<bool> forget(String hardwareId) async {
    // Capture the platform handle before disconnect drops the mapping: a bond
    // is keyed by the platform's id, not by ours.
    final String? platformId = _platformIds[hardwareId];
    await disconnect(hardwareId);
    // Unlike a disconnect, this device is leaving the account. Keeping its
    // charge would leave a reading with nothing to attach to, and would
    // reappear against the next device to reuse the identifier.
    _batteries.remove(hardwareId);
    _advertisedNames.remove(hardwareId);
    _gpsSignals.remove(hardwareId);
    _deviceInformation.remove(hardwareId);
    if (!_batteryStates.isClosed) _batteryStates.add(currentBatteryLevels);
    if (!_gpsSignalStates.isClosed) _gpsSignalStates.add(currentGpsSignals);
    if (!_deviceInformationStates.isClosed) {
      _deviceInformationStates.add(currentDeviceInformation);
    }

    // Nothing to bond against if we never learned the platform handle, which
    // is the case for a device paired in an earlier app run and not yet seen
    // again. Reporting false is right — we did not clear a bond.
    if (platformId == null) return false;
    if (!Platform.isAndroid) return false;
    return _backend.removeBond(platformId);
  }

  @override
  Stream<Map<String, DeviceLinkState>> linkStates() async* {
    yield currentLinkStates;
    yield* _linkStates.stream;
  }

  @override
  Map<String, DeviceLinkState> get currentLinkStates =>
      Map<String, DeviceLinkState>.unmodifiable(_links);

  @override
  Stream<Map<String, DeviceBattery>> batteryLevels() async* {
    yield currentBatteryLevels;
    yield* _batteryStates.stream;
  }

  @override
  Map<String, DeviceBattery> get currentBatteryLevels =>
      Map<String, DeviceBattery>.unmodifiable(_batteries);

  @override
  Stream<Map<String, DeviceGpsSignal>> gpsSignals() async* {
    yield currentGpsSignals;
    yield* _gpsSignalStates.stream;
  }

  @override
  Map<String, DeviceGpsSignal> get currentGpsSignals =>
      Map<String, DeviceGpsSignal>.unmodifiable(_gpsSignals);

  @override
  Stream<Map<String, DeviceInformation>> deviceInformation() async* {
    yield currentDeviceInformation;
    yield* _deviceInformationStates.stream;
  }

  @override
  Map<String, DeviceInformation> get currentDeviceInformation =>
      Map<String, DeviceInformation>.unmodifiable(_deviceInformation);

  @override
  Future<void> dispose() async {
    for (final SharedDeviceFeed<PositionFix> feed
        in List<SharedDeviceFeed<PositionFix>>.of(_gpsFeeds.values)) {
      await feed.close();
    }
    _gpsFeeds.clear();
    for (final StreamSubscription<BleConnectionState> watcher
        in _linkWatchers.values) {
      await watcher.cancel();
    }
    _linkWatchers.clear();
    for (final _GpsLink link in _gpsLinks.values) {
      await link.close();
    }
    _gpsLinks.clear();
    for (final _ObdSession session in _obdSessions.values) {
      await session.client.dispose();
    }
    _obdSessions.clear();
    for (final BleConnection connection in _connections.values) {
      await connection.disconnect();
    }
    _connections.clear();
    _platformIds.clear();
    _advertisedNames.clear();
    _links.clear();
    _batteries.clear();
    _gpsSignals.clear();
    _deviceInformation.clear();
    await _backend.dispose();
    await _linkStates.close();
    await _carAnswerStates.close();
    await _batteryStates.close();
    await _gpsSignalStates.close();
    await _deviceInformationStates.close();
  }

  /// Follows a link so a mid-drive dropout reaches the card rather than
  /// leaving it showing a connection that died twenty minutes ago.
  /// Whether an adapter that dropped was in use or sitting idle.
  static String _obdActivity(_ObdSession? session) => session == null
      ? ''
      : ', ${session.polls} OBD polls running, '
            'last reply ${_ago(session.transport.lastReply)}';

  static String _ago(DateTime? at) =>
      at == null ? 'never' : '${DateTime.now().difference(at).inSeconds} s ago';

  void _watchLink(String hardwareId, BleConnection connection) {
    _linkWatchers[hardwareId] = connection.state.listen((
      BleConnectionState state,
    ) {
      if (state == BleConnectionState.disconnected) {
        debugPrint(
          'Orion: link $hardwareId dropped, '
          'opened ${_ago(_linkedAt[hardwareId])}'
          '${_obdActivity(_obdSessions[hardwareId])}',
        );
        _linkWatchers.remove(hardwareId)?.cancel();
        unawaited(_gpsLinks.remove(hardwareId)?.close());
        unawaited(_closeObdSession(hardwareId));
        _connections.remove(hardwareId);
        _links.remove(hardwareId);
        _publish();
        // A dropped connection goes quiet but does not close its input, so the
        // feed has to be told. Left open it would look like a receiver with
        // nothing to say, and every later subscriber would join it.
        unawaited(_gpsFeeds[hardwareId]?.close());
        return;
      }
      _setLink(hardwareId, _toLinkState(state));
    });
  }

  /// Asks the device what it is, once per link.
  ///
  /// Off the standby connection that is already open, and off the main thread
  /// of the connect: five GATT reads take a moment, and nothing about the card
  /// should wait on a model number. The result arrives on
  /// [deviceInformation] whenever it arrives.
  ///
  /// Skipped entirely once we already hold an answer. It cannot change while
  /// the link is up — a firmware flash drops the connection — so re-reading on
  /// every reconnect would spend five round trips to confirm what is already
  /// on screen.
  ///
  /// Skipped for an OBD-II adapter too. The generic ELM327 clones
  /// publish no Device Information Service at all, and five reads that each
  /// return null is five round trips on a link the OBD layer is about to take
  /// over.
  ///
  /// A failure is swallowed rather than reported: nothing depends on this, and
  /// a link that dropped mid-read is already about to be reported as
  /// disconnected by the watcher. Leaving the entry unset is right — it means
  /// "not answered yet", so the next connect asks again.
  Future<void> _readDeviceInformation(
    String hardwareId,
    BleConnection connection,
    ApiDeviceType type,
  ) async {
    if (!type.isGps) return;
    if (_deviceInformation.containsKey(hardwareId)) return;

    try {
      final DeviceInformation info = _toDeviceInformation(
        await spring.readDeviceInformation(connection),
      );
      _setDeviceInformation(hardwareId, info);
    } catch (_) {
      // Deliberately silent; see above.
    }
  }

  /// Spring's reading of the service, in Orion's own type.
  static DeviceInformation _toDeviceInformation(
    spring.DeviceInformation info,
  ) => DeviceInformation(
    modelNumber: info.modelNumber,
    serialNumber: info.serialNumber,
    firmwareRevision: info.firmwareRevision,
    hardwareRevision: info.hardwareRevision,
    manufacturer: info.manufacturer,
  );

  void _setDeviceInformation(String hardwareId, DeviceInformation info) {
    if (_deviceInformation[hardwareId] == info) return;
    _deviceInformation[hardwareId] = info;
    if (_deviceInformationStates.isClosed) return;
    _deviceInformationStates.add(currentDeviceInformation);
  }

  /// The Mini's reading of the battery byte.
  ///
  /// `racebox_ble` exposes the raw byte because on a Micro it is the supply
  /// voltage instead — see [_reportsCharge].
  static DeviceBattery _toBattery(RaceBoxData reading) => DeviceBattery(
    percent: reading.batteryPercent.clamp(0, 100),
    isCharging: reading.isCharging,
  );

  void _setBattery(String hardwareId, DeviceBattery battery) {
    if (_batteries[hardwareId] == battery) return;
    _batteries[hardwareId] = battery;
    if (_batteryStates.isClosed) return;
    _batteryStates.add(currentBatteryLevels);
  }

  /// The receiver's reading of its own GPS solution.
  ///
  /// Public and `@visibleForTesting` rather than private: `RaceBoxData`'s
  /// constructor is public, so a test can build one directly and check this
  /// mapping without decoding raw UBX bytes.
  ///
  /// Accuracy is reported only for a fix the receiver vouches for — the same
  /// [GnssReading.hasValidPosition] test [_fixesOf] uses to decide
  /// whether a reading is worth recording — because the error radius on an
  /// invalid fix is not a real number to hand a driver.
  @visibleForTesting
  static DeviceGpsSignal toGpsSignal(GnssReading reading) => DeviceGpsSignal(
    satellites: reading.satellites,
    accuracyM: reading.hasValidPosition
        ? reading.horizontalAccuracyM.round()
        : null,
  );

  void _setGpsSignal(String hardwareId, DeviceGpsSignal signal) {
    if (_gpsSignals[hardwareId] == signal) return;
    _gpsSignals[hardwareId] = signal;
    if (_gpsSignalStates.isClosed) return;
    _gpsSignalStates.add(currentGpsSignals);
  }

  /// Resolves the identifier this device will be recorded under.
  ///
  /// The ladder, in order:
  ///
  /// 1. An identifier the **device** published. Identical on both platforms,
  ///    so a device that offers one can never be claimed twice.
  /// 2. Android's `remoteId`, which is the hardware MAC.
  /// 3. iOS's Core Bluetooth UUID, which is not derived from the peripheral
  ///    at all and is therefore the last resort.
  ///
  /// Only rung 1 is device-specific, so it lives with the device family; a
  /// RaceBox or DauntlessOBD publishes its serial in the advertised name, while
  /// a generic ELM327 clone publishes nothing and falls straight through.
  (String, DeviceIdentitySource) _resolveIdentity(DiscoveredDevice device) {
    final String? reported = _deviceReportedId(device.name, device.type);
    if (reported != null) {
      return (reported, DeviceIdentitySource.deviceReported);
    }
    if (Platform.isAndroid) {
      return (
        device.platformId.toUpperCase(),
        DeviceIdentitySource.platformMacAddress,
      );
    }
    return (
      device.platformId.toUpperCase(),
      DeviceIdentitySource.platformOpaqueId,
    );
  }

  /// An identifier the device advertises about itself, or null.
  ///
  /// `RaceBox Mini 3241059358` and `DRG70-204518` both end in one. It resolves
  /// the same on both platforms, where a platform handle does not, so it is
  /// what makes these immune to the iOS/Android identity split. The RaceBox
  /// pattern belongs to `racebox_ble`, which also filters the scan with it.
  ///
  /// Also read backwards by [_matches], so pairing and reconnecting agree on
  /// what a device is called.
  static String? _deviceReportedId(String advertisedName, ApiDeviceType type) {
    switch (type) {
      case ApiDeviceType.raceBoxMini:
        final String? serial = raceBoxSerialFrom(advertisedName);
        return serial == null ? null : 'RACEBOX-$serial';
      case ApiDeviceType.dragy:
        // shortcut: the suffix is assumed fixed per unit, which no real Dragy
        // has confirmed. If it changes between power cycles, record the Device
        // Information serial (2a25) instead.
        final String? suffix = _dragySuffix
            .firstMatch(advertisedName.trim())
            ?.group(1);
        return suffix == null ? null : 'DRAGY-${suffix.toUpperCase()}';
      case ApiDeviceType.veepeak:
        final String? serial = dauntlessSerialFrom(advertisedName);
        return serial == null ? null : 'DAUNTLESS-$serial';
      case ApiDeviceType.unknown:
        return null;
    }
  }

  static final RegExp _dragySuffix = RegExp(
    r'^DRG(?:70|PR|LT)-([0-9a-z]{4,})$',
    caseSensitive: false,
  );

  /// The GATT shapes a family is known to use, likeliest first.
  static List<DeviceProfile> _profilesFor(ApiDeviceType type) => switch (type) {
    ApiDeviceType.raceBoxMini => <DeviceProfile>[raceBoxProfile],
    ApiDeviceType.dragy => <DeviceProfile>[dragyProfile],
    ApiDeviceType.veepeak => _adapterProfiles,
    ApiDeviceType.unknown => const <DeviceProfile>[],
  };

  /// ELM327 over BLE is one protocol behind whichever serial-port service the
  /// adapter's radio module came with.
  ///
  /// Only `fff0` has been confirmed on a real adapter.
  static const List<DeviceProfile> _adapterProfiles = <DeviceProfile>[
    elm327Profile,
    DeviceProfile(
      name: 'ELM327 on 18f0',
      serviceUuid: '18f0',
      writeCharacteristicUuid: '2af1',
      notifyCharacteristicUuid: '2af0',
    ),
    DeviceProfile(
      name: 'ELM327 on ffe0',
      serviceUuid: 'ffe0',
      writeCharacteristicUuid: 'ffe1',
      notifyCharacteristicUuid: 'ffe1',
    ),
  ];

  /// Names OBD-II adapters are sold under. Bare radio-module names (`BT04-A`,
  /// `HM-10`) are left to the full list: they are on far more than adapters.
  static final _NameOnlyProfile _knownAdapters = _NameOnlyProfile(
    'known OBD-II adapter',
    RegExp(
      'obd|elm327|veepeak|v-?link|vgate|^icar|carista|konnwei|bluedriver'
      '|fixd|unicarscan|lelink',
      caseSensitive: false,
    ),
  );

  /// Everything that says what it is. A list of bare UUIDs is no help in
  /// finding an adapter.
  static final _NameOnlyProfile _anyNamedDevice = _NameOnlyProfile(
    'any named device',
    RegExp(r'\S'),
  );

  void _setLink(String key, DeviceLinkState state) {
    if (_links[key] == state) return;
    debugPrint('Orion: link $key ${state.name}');
    _links[key] = state;
    _publish();
  }

  void _publish() {
    // What a car said over a link says nothing once that link is gone.
    final int known = _carAnswers.length;
    _carAnswers.removeWhere(
      (String id, _) => _links[id] != DeviceLinkState.connected,
    );
    if (_carAnswers.length != known) _publishCarAnswers();
    if (_linkStates.isClosed) return;
    _linkStates.add(currentLinkStates);
  }

  static DeviceLinkState _toLinkState(BleConnectionState state) =>
      switch (state) {
        BleConnectionState.connected => DeviceLinkState.connected,
        BleConnectionState.connecting => DeviceLinkState.connecting,
        BleConnectionState.disconnected => DeviceLinkState.disconnected,
      };

  static BluetoothAvailability _toAvailability(BleAvailability availability) =>
      switch (availability) {
        BleAvailability.ready => BluetoothAvailability.ready,
        BleAvailability.denied => BluetoothAvailability.denied,
        BleAvailability.deniedForever => BluetoothAvailability.deniedForever,
        BleAvailability.adapterOff => BluetoothAvailability.adapterOff,
        BleAvailability.unsupported => BluetoothAvailability.unsupported,
      };

  /// Maps `ble_core`'s exceptions onto the app's neutral failure type, the
  /// same way provider error codes are mapped at the auth boundary.
  static BluetoothFailure _toFailure(
    BleException error, {
    StackTrace? stackTrace,
  }) {
    final BluetoothFailureReason reason = switch (error) {
      BleUnavailableException() => BluetoothFailureReason.permissionDenied,
      BleProfileException() => BluetoothFailureReason.wrongDevice,
      BleConnectionException() ||
      BleTimeoutException() => BluetoothFailureReason.connectionFailed,
      _ => BluetoothFailureReason.unknown,
    };
    return BluetoothFailure(reason, cause: error, stackTrace: stackTrace);
  }
}

/// The decoder on one GPS device's link, and what hangs off it.
class _GpsLink {
  _GpsLink(this.client);

  final UbxStreamClient<GnssReading> client;
  StreamSubscription<GnssReading>? readings;
  Timer? batteryPoll;

  /// Whether the last packet carried a usable position.
  bool? positionValid;

  Future<void> close() async {
    batteryPoll?.cancel();
    await readings?.cancel();
    await client.dispose();
  }
}

/// A scan filter on the advertised name alone.
///
/// The stock check also rejects a device advertising a different service, and
/// adapters advertise whatever their radio module came with.
class _NameOnlyProfile extends DeviceProfile {
  _NameOnlyProfile(String name, RegExp pattern)
    : super(
        name: name,
        serviceUuid: elm327Profile.serviceUuid,
        writeCharacteristicUuid: elm327Profile.writeCharacteristicUuid,
        notifyCharacteristicUuid: elm327Profile.notifyCharacteristicUuid,
        namePattern: pattern,
      );

  @override
  bool matches(BleDeviceLike device) => namePattern!.hasMatch(device.name);
}

/// One adapter's conversation, kept for as long as its link is up.
class _ObdSession {
  _ObdSession(this.connection, {required Duration replyTimeout})
    : transport = _ElmTransport(connection, replyTimeout: replyTimeout);

  final BleConnection connection;
  final _ElmTransport transport;
  late final Elm327Client client = Elm327Client(transport);

  /// The setup or check under way, for a second poll to wait on.
  Future<void>? setup;

  bool needsSetup = true;

  /// How many polls are reading from the car.
  int polls = 0;

  /// Whether the car is being asked outside a poll.
  bool checking = false;
}

/// Ends one OBD poll from outside its generator, polling yet or not.
class _ObdStop {
  PidPoller? poller;
  bool requested = false;

  void call() {
    requested = true;
    poller?.stop();
  }
}

/// The adapter's side of the conversation: bounded, and written to the log.
///
/// **Bounded** because `Elm327Client` waits for a `>` prompt with no limit. A
/// link that drops with a command in flight, or an adapter that swallows one,
/// left the poller waiting for the rest of the session with nothing reported.
///
/// **Logged** because the app only sees the outcome.
/// A refused channel, a sleeping ECU and an adapter that never answers all
/// reach the app as "no data". Only the raw replies tell them apart.
class _ElmTransport extends BleElm327Transport {
  _ElmTransport(super.connection, {required this.replyTimeout});

  final Duration replyTimeout;

  Completer<void>? _prompt;

  /// When the adapter last sent anything.
  DateTime? lastReply;

  /// Covers the setup and the first few rounds of polling, which is where a
  /// session is won or lost. Polling runs for hours after that.
  static const int _maxLines = 60;

  int _lines = 0;

  /// Gives a new poll its own share of the log.
  void restartLog() => _lines = 0;

  @override
  Stream<List<int>> get input => super.input.map((List<int> bytes) {
    _log('<', bytes);
    lastReply = DateTime.now();
    final Completer<void>? prompt = _prompt;
    if (prompt != null && !prompt.isCompleted && bytes.contains(0x3E)) {
      prompt.complete();
    }
    return bytes;
  });

  @override
  Future<void> write(List<int> bytes) async {
    _log('>', bytes);
    // Before the write, because the reply can beat its completion.
    final Completer<void> prompt = _prompt = Completer<void>();
    await super.write(bytes);
    // The client awaits this call, so a timeout here ends the poll as a link
    // failure rather than counting against the channel being asked for.
    await prompt.future.timeout(
      replyTimeout,
      onTimeout: () {
        // Past the logging limit too: this is the command that went missing.
        _lines = 0;
        _log('no reply to', bytes);
        throw TimeoutException('No reply from the adapter', replyTimeout);
      },
    );
  }

  void _log(String direction, List<int> bytes) {
    if (_lines >= _maxLines) return;
    _lines++;
    final String text = String.fromCharCodes(
      bytes,
    ).replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
    debugPrint('Orion/obd: $direction $text');
  }
}
