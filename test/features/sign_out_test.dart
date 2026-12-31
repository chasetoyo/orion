import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';
import 'package:orion/core/storage/key_value_store.dart';
import 'package:orion/core/storage/storage_providers.dart';
import 'package:orion/core/theme/theme_controller.dart';
import 'package:orion/features/auth/application/sign_out_controller.dart';
import 'package:orion/features/lap_timer/application/lap_timer_state.dart';
import 'package:orion/features/lap_timer/application/selected_track_controller.dart';
import 'package:orion/features/lap_timer/application/session_recorder.dart';
import 'package:orion/features/sessions/application/playback_view_controller.dart';
import 'package:orion/features/settings/application/units_controller.dart';
import 'package:orion/features/shell/shell_tab.dart';
import 'package:orion/services/analytics/usage_sharing_controller.dart';
import 'package:orion/services/api/models/api_session.dart';
import 'package:orion/services/auth/auth_providers.dart';
import 'package:orion/services/auth/auth_user.dart';
import 'package:orion/services/bluetooth/bluetooth_providers.dart';
import 'package:orion/services/database/database_providers.dart';
import 'package:orion/services/database/stored_track.dart';
import 'package:orion/services/media/media_providers.dart';
import 'package:orion/services/obd/obd_providers.dart';
import 'package:orion/services/telemetry/paired_gps_device.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_bluetooth_service.dart';
import '../support/fake_profile_photo_store.dart';
import '../support/fake_session_store.dart';
import '../support/fake_track_store.dart';
import '../support/session_fixtures.dart';

const AuthUser _driver = AuthUser(
  id: 'uid-1',
  email: 'driver@example.com',
  isEmailVerified: true,
);

class _RunningRecorder extends SessionRecorder {
  @override
  LapTimerState build() => const LapTimerState(phase: LapTimerPhase.running);
}

/// Signing out is the one action in the app that deletes things a driver did
/// not ask to delete, so what it takes and what it leaves are both tested.
void main() {
  late FakeAuthService auth;
  late FakeTrackStore tracks;
  late FakeSessionStore sessions;
  late FakeBluetoothService bluetooth;
  late FakeProfilePhotoStore photos;
  late InMemoryKeyValueStore prefs;
  late ProviderContainer container;

  setUp(() {
    auth = FakeAuthService(initialUser: _driver);
    tracks = FakeTrackStore(<StoredTrack>[
      storedTrack(id: 'summit', name: 'Summit Point'),
      storedTrack(id: 'own', name: 'My lot', userId: 'uid-1'),
    ]);
    sessions = FakeSessionStore();
    bluetooth = FakeBluetoothService();
    photos = FakeProfilePhotoStore();
    prefs = InMemoryKeyValueStore();

    container = ProviderContainer(
      overrides: <Override>[
        authServiceProvider.overrideWithValue(auth),
        keyValueStoreProvider.overrideWithValue(prefs),
        trackStoreProvider.overrideWithValue(tracks),
        sessionStoreProvider.overrideWithValue(sessions),
        bluetoothServiceProvider.overrideWithValue(bluetooth),
        profilePhotoStoreProvider.overrideWithValue(photos),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<VoidResult> signOut() =>
      container.read(signOutControllerProvider.notifier).signOut();

  /// The state a phone is in after a weekend at a track: a catalogue, a
  /// picked layout, paired hardware, a photo, and the driver's own display
  /// settings.
  Future<void> seedAnAccountsData() async {
    await sessions.upsertSessions(<ApiSession>[session()]);
    await prefs.setString(pairedRaceBoxKey, 'racebox-1');
    await prefs.setString(pairedObdAdapterKey, 'veepeak-1');
    await prefs.setString('lapTimer.trackConfigId', 'summit-club');
    await prefs.setString('tracks.lastSyncedAt', '2026-08-01T00:00:00Z');
    await prefs.setString(ThemeModeController.storageKey, 'dark');
    await prefs.setString(UnitsController.storageKey, 'metric');
    await prefs.setBool(PlaybackViewController.onMapKey, value: false);
    photos.photos['/photo?v=1'] = Uint8List(1);
  }

  test('ends the session', () async {
    final VoidResult result = await signOut();

    expect(result.isOk, isTrue);
    expect(auth.calls, contains('signOut'));
    expect(auth.currentUser, isNull);
  });

  test('clears the caches, the preferences and the photo', () async {
    await seedAnAccountsData();

    await signOut();

    expect((await tracks.allTracks()).single.id, 'summit');
    expect(await sessions.count(), 0);
    expect(readPairedGpsDevice(prefs)?.hardwareId, isNull);
    expect(prefs.getString(pairedObdAdapterKey), isNull);
    expect(prefs.getString('lapTimer.trackConfigId'), isNull);
    expect(prefs.getString('tracks.lastSyncedAt'), isNull);
    expect(photos.photos, isEmpty);
  });

  test('keeps the settings that describe the phone, not the account', () async {
    await seedAnAccountsData();
    await prefs.setString(PlaybackTabController.storageKey, 'graphs');
    await prefs.setBool(UsageSharingController.storageKey, value: false);

    await signOut();

    expect(prefs.getString(ThemeModeController.storageKey), 'dark');
    expect(prefs.getString(UnitsController.storageKey), 'metric');
    expect(prefs.getBool(PlaybackViewController.onMapKey), isFalse);
    expect(prefs.getString(PlaybackTabController.storageKey), 'graphs');
    expect(prefs.getBool(UsageSharingController.storageKey), isFalse);
  });

  test('takes a preference no one remembered to name', () async {
    await prefs.setString('some.laterFeature', 'value');

    await signOut();

    // The point of clearing by enumeration: a feature that starts persisting
    // something new is covered without anyone adding it to a list.
    expect(prefs.getString('some.laterFeature'), isNull);
  });

  test("drops the links to the account's hardware", () async {
    await seedAnAccountsData();

    await signOut();

    expect(
      bluetooth.disconnected,
      containsAll(<String>['racebox-1', 'veepeak-1']),
    );
  });

  test('leaves the radio alone when nothing is paired', () async {
    await signOut();

    expect(bluetooth.disconnected, isEmpty);
  });

  test('providers holding a cleared preference are rebuilt', () async {
    await prefs.setString('lapTimer.trackConfigId', 'summit-club');
    expect(container.read(selectedTrackConfigIdProvider), 'summit-club');
    container.read(shellTabProvider.notifier).select(ShellTab.sessions);

    await signOut();

    // The store is mutated in place and announces nothing, so a provider that
    // read a key during `build` would otherwise still be holding it.
    expect(container.read(selectedTrackConfigIdProvider), isNull);
    expect(container.read(shellTabProvider), ShellTab.lapTimer);
  });

  test('a sign-out that failed keeps the account data', () async {
    await seedAnAccountsData();
    auth.nextFailure = const NetworkFailure();

    final VoidResult result = await signOut();

    expect(result, isA<Err<void>>());
    expect(auth.currentUser, isNotNull);
    // Wiping the phone under a driver who is still signed in is the worse of
    // the two failures.
    expect(readPairedGpsDevice(prefs)?.hardwareId, 'racebox-1');
    expect(await tracks.allTracks(), hasLength(2));
    expect(photos.photos, hasLength(1));
  });

  group('a session that ended without sign-out', () {
    test('takes the cached data and keeps the phone settings', () async {
      await seedAnAccountsData();

      await container
          .read(signOutControllerProvider.notifier)
          .clearAfterLostSession();

      expect((await tracks.allTracks()).single.id, 'summit');
      expect(await sessions.count(), 0);
      expect(photos.photos, isEmpty);
      expect(prefs.getString(ThemeModeController.storageKey), 'dark');
    });

    test('leaves everything while a drive is recording', () async {
      await seedAnAccountsData();
      final ProviderContainer recording = ProviderContainer(
        parent: container,
        overrides: <Override>[
          sessionRecorderProvider.overrideWith(_RunningRecorder.new),
          signOutControllerProvider.overrideWith(SignOutController.new),
        ],
      );
      addTearDown(recording.dispose);

      await recording
          .read(signOutControllerProvider.notifier)
          .clearAfterLostSession();

      expect(await tracks.allTracks(), hasLength(2));
      expect(readPairedGpsDevice(prefs)?.hardwareId, 'racebox-1');
      expect(bluetooth.disconnected, isEmpty);
    });
  });

  test('the shell opens on the timer', () {
    expect(container.read(shellTabProvider), ShellTab.lapTimer);
  });
}
