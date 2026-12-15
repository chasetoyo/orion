import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/session_analysis_controller.dart';

/// Chooses what the analysis measures against.
///
/// A sheet, per the no-dialogs rule. Choosing re-runs the analysis from the
/// samples already fetched, so it costs nothing on the wire.
Future<void> showAnalysisReferenceSheet({
  required BuildContext context,
  required String sessionId,
  required List<int> lapNumbers,
}) {
  return showRlSheet<void>(
    context: context,
    builder: (BuildContext sheetContext) =>
        _AnalysisReferenceSheet(sessionId: sessionId, lapNumbers: lapNumbers),
  );
}

class _AnalysisReferenceSheet extends ConsumerWidget {
  const _AnalysisReferenceSheet({
    required this.sessionId,
    required this.lapNumbers,
  });

  final String sessionId;
  final List<int> lapNumbers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final int? chosen = ref.watch(analysisReferenceLapProvider(sessionId));
    final SessionAnalysisController controller = ref.read(
      sessionAnalysisControllerProvider(sessionId).notifier,
    );

    void pick(int? lapNumber) {
      controller.setReferenceLap(lapNumber);
      Navigator.of(context).pop();
    }

    return RlSheet(
      title: strings.analysisReferenceSheetTitle,
      children: <Widget>[
        RlListRow(
          label: strings.analysisReferenceNone,
          value: chosen == null ? null : null,
          trailing: _Mark(isSelected: chosen == null),
          onTap: () => pick(null),
        ),
        for (final int lapNumber in lapNumbers)
          RlListRow(
            label: strings.sessionSummaryLapNumber(lapNumber),
            trailing: _Mark(isSelected: chosen == lapNumber),
            onTap: () => pick(lapNumber),
          ),
      ],
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.isSelected});

  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Icon(
      isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
      size: 22,
      color: isSelected ? palette.accent : palette.inkFaint,
    );
  }
}
