import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../services/api/models/api_driver.dart';
import '../../../../widgets/rl_avatar.dart';
import '../../application/drivers.dart';

/// Another driver's photo, or their initials.
class DriverAvatar extends ConsumerWidget {
  const DriverAvatar({required this.driver, required this.diameter, super.key});

  final ApiDriver driver;
  final double diameter;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RlAvatar(
    diameter: diameter,
    bytes: ref
        .watch(driverPhotoProvider((driverId: driver.id, url: driver.photoUrl)))
        .valueOrNull,
    fallbackLabel: driver.displayName,
  );
}
