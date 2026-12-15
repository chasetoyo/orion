import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_session.dart';
import '../../../../widgets/rl_segmented.dart';
import '../../application/session_type_controller.dart';
import 'session_type_display.dart';

/// The discipline chooser, at the head of the lap timer.
///
/// **One control, edge to edge, above whichever body it selects.** What the
/// driver is about to do decides which timer they get — a circuit session needs
/// a track and a start line, a free drive needs neither — so the choice cannot
/// live inside a screen that has already assumed one. A full-width segmented
/// control rather than a row of chips because there are exactly two answers and
/// one of them is always in force: the thumb's position *is* the current state,
/// with nothing to read to find it.
class SessionTypeToggle extends ConsumerWidget {
  const SessionTypeToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SessionType selected = ref.watch(sessionTypeProvider);

    // `selectable`, not `values`: the app reads four disciplines off the wire
    // and offers the two it can honestly run.
    final List<SessionType> types = SessionType.selectable;

    return RlSegmented(
      semanticLabel: strings.sessionTypeSection,
      selectedIndex: types.indexOf(selected),
      segments: <RlSegment>[
        for (final SessionType type in types)
          RlSegment(label: type.label(strings), icon: type.icon),
      ],
      onSelected: (int index) =>
          ref.read(sessionTypeProvider.notifier).select(types[index]),
    );
  }
}
