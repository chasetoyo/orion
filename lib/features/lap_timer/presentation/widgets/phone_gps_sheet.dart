import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_device.dart';
import '../../../../services/location/location_providers.dart';
import '../../../../services/telemetry/telemetry_providers.dart';
import '../../../../widgets/rl_activity_dots.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../devices/presentation/widgets/device_card.dart';
import '../../application/location_access.dart';
import '../../application/session_readiness.dart';

/// Offers the handset when the paired logger is not covering GPS, and holds
/// the driver here until the phone can actually do the job.
///
/// Returns true only once there is a fix, which is the whole reason this is a
/// sheet with a waiting state rather than a confirmation. The stopwatch has
/// nothing to show without one, and a driver who has committed to a session can
/// do less about a receiver still searching than one who is still standing on
/// the pre-flight screen.
Future<bool> showPhoneGpsSheet({required BuildContext context}) async {
  final bool? started = await showRlSheet<bool>(
    context: context,
    builder: (BuildContext sheetContext) => const _PhoneGpsSheet(),
  );
  return started ?? false;
}

class _PhoneGpsSheet extends ConsumerStatefulWidget {
  const _PhoneGpsSheet();

  @override
  ConsumerState<_PhoneGpsSheet> createState() => _PhoneGpsSheetState();
}

class _PhoneGpsSheetState extends ConsumerState<_PhoneGpsSheet> {
  bool _waiting = false;

  /// Set the moment the pop is scheduled. A fix arriving on the same frame the
  /// sheet is closing would otherwise pop the route underneath it.
  bool _leaving = false;

  /// Takes the choice, then waits it out.
  ///
  /// The override is **not** undone if the driver backs out from here. By this
  /// point the choice has been made and the timer screen says so in a notice
  /// carrying a one-tap way back to the logger — and without that rule a
  /// dismissal by drag would quietly mean something different from a tap on
  /// Cancel.
  void _useThePhone() {
    ref.read(phoneGpsOverrideProvider.notifier).set(value: true);
    setState(() => _waiting = true);
    // The listener below only fires on a change, so a phone that already has a
    // fix — a driver who pulled the logger out of the car mid-afternoon —
    // would sit here waiting for news that already arrived.
    _startIfReady(ref.read(sessionReadinessProvider).gps.isReady);
  }

  void _startIfReady(bool isReady) {
    if (!_waiting || _leaving || !isReady) return;
    _leaving = true;
    Navigator.of(context).pop(true);
  }

  Future<void> _resolveLocation(ReadyBlocker blocker) async {
    await clearLocationBlock(ref.read(locationServiceProvider), blocker);
    if (!mounted) return;
    ref.invalidate(locationAvailabilityProvider);
  }

  @override
  Widget build(BuildContext context) {
    // Listened to rather than read in `build`: the sheet closes on a fact about
    // a receiver, which lands whenever it lands, and popping a route from
    // inside a build is an error.
    ref.listen<bool>(
      sessionReadinessProvider.select(
        (SessionReadiness readiness) => readiness.gps.isReady,
      ),
      (bool? _, bool isReady) => _startIfReady(isReady),
    );

    if (!_waiting) return _Offer(onConfirm: _useThePhone);

    final ReadyBlocker? blocker = ref.watch(
      sessionReadinessProvider.select(
        (SessionReadiness readiness) => readiness.gps.blocker,
      ),
    );
    // A driver with a RaceBox may never have been asked for location at all —
    // the logger has its own receiver — so the fallback is exactly where that
    // permission comes due. Without this branch the sheet would wait forever
    // for a fix nothing was ever going to produce.
    if (isLocationBlocker(blocker)) {
      return _LocationBlocked(
        blocker: blocker!,
        onResolve: () => _resolveLocation(blocker),
      );
    }

    return const _Waiting();
  }
}

/// The question itself: your logger is quiet, the phone is here.
class _Offer extends StatelessWidget {
  const _Offer({required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlSheet(
      icon: Icons.smartphone_rounded,
      title: strings.timerPhoneGpsTitle,
      message: strings.timerPhoneGpsBody(
        DeviceCard.typeLabel(strings, ApiDeviceType.raceBoxMini),
      ),
      children: <Widget>[
        RlButton(label: strings.timerPhoneGpsConfirm, onPressed: onConfirm),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          label: strings.actionCancel,
          variant: RlButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// The phone has been asked and has not answered yet.
///
/// Deliberately holds the driver rather than opening the stopwatch on
/// "Acquiring…": here they can move the car, put the phone on the dash, or back
/// out and go and wake the logger. Ten metres down the pit lane they can do
/// none of that.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlSheet(
      icon: Icons.satellite_alt_rounded,
      title: strings.timerPhoneGpsWaitingTitle,
      message: strings.timerPhoneGpsWaitingBody,
      children: <Widget>[
        const Center(child: RlActivityDots()),
        const SizedBox(height: AppSpacing.lg),
        RlButton(
          label: strings.actionCancel,
          variant: RlButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// The phone cannot cover the session either, and only the driver can change
/// that. One button, and it is the one that clears this particular blocker.
class _LocationBlocked extends StatelessWidget {
  const _LocationBlocked({required this.blocker, required this.onResolve});

  final ReadyBlocker blocker;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlSheet(
      icon: Icons.location_disabled_rounded,
      title: strings.timerPhoneGpsBlockedTitle,
      message: blocker == ReadyBlocker.locationService
          ? strings.timerPhoneGpsNeedsService
          : strings.timerPhoneGpsNeedsPermission,
      children: <Widget>[
        RlButton(
          label: blocker == ReadyBlocker.locationPermission
              ? strings.timerPhoneGpsAllow
              : strings.timerPhoneGpsSettings,
          onPressed: onResolve,
        ),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          label: strings.actionCancel,
          variant: RlButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
