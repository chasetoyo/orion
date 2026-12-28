import 'package:material_ui/material_ui.dart';

import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_session.dart';

/// How a discipline is named and drawn, everywhere it is shown.
///
/// An extension rather than fields on [SessionType] itself: the enum lives in
/// the API layer, which knows nothing of `AppStrings` or Material icons and
/// must go on knowing nothing of them.
extension SessionTypeDisplay on SessionType {
  String label(AppStrings strings) => switch (this) {
    SessionType.circuit => strings.sessionTypeCircuit,
    SessionType.hillClimb => strings.sessionTypeHillClimb,
    SessionType.freeDrive => strings.sessionTypeFreeDrive,
    SessionType.drag => strings.sessionTypeDrag,
  };

  IconData get icon => switch (this) {
    // A flag, a gradient, a plain car and a bolt — each one read at a glance
    // rather than a badge that has to be learned.
    SessionType.circuit => Icons.flag_outlined,
    SessionType.hillClimb => Icons.terrain_outlined,
    SessionType.freeDrive => Icons.directions_car_outlined,
    SessionType.drag => Icons.bolt_outlined,
  };
}
