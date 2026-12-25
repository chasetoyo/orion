import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/result/app_failure.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../widgets/rl_notice.dart';
import '../../application/devices_controller.dart';

/// A queued pairing or unpairing the server refused when it finally reached it.
///
/// On both device pages, whichever input it was about: the driver was told it
/// had worked, days ago and probably in a paddock, so it has to be said
/// wherever they next look.
class DeviceQueueNotice extends ConsumerWidget {
  const DeviceQueueNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppFailure? failure = ref.watch(
      devicesControllerProvider.select(
        (DevicesState state) => state.queueFailure,
      ),
    );
    if (failure == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: RlNotice(
        message: context.strings.devicesQueueRejected(
          failure.describe(context.strings),
        ),
        actionLabel: context.strings.actionClose,
        onAction: () =>
            ref.read(devicesControllerProvider.notifier).clearQueueFailure(),
      ),
    );
  }
}
