import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_choice_row.dart';
import '../../../../widgets/rl_sheet.dart';
import 'track_layout_mark.dart';

/// The outline beside each name.
const double _previewWidth = 64;
const double _previewHeight = 44;

/// Asks which of [layouts], returning its id or null if nothing was picked.
Future<String?> showLayoutPicker(
  BuildContext context, {
  required String title,
  required List<StoredTrackConfig> layouts,
  String? currentId,
}) {
  final AppPalette palette = context.palette;
  return showRlSheet<String>(
    context: context,
    builder: (BuildContext sheet) => RlSheet(
      title: title,
      children: <Widget>[
        for (final StoredTrackConfig config in layouts)
          RlChoiceRow(
            label: config.name,
            leading: TrackLayoutMark(
              config: config,
              size: _previewWidth,
              height: _previewHeight,
              strokeWidth: 2,
              padding: AppSpacing.xs,
              color: config.id == currentId ? palette.accent : palette.ink,
            ),
            selected: config.id == currentId,
            onTap: () => Navigator.of(sheet).pop(config.id),
          ),
      ],
    ),
  );
}
