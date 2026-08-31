import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_track.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_text_field.dart';
import '../../application/track_editor_controller.dart';
import '../../application/track_filters.dart';

/// The frame the last step sits in: a panel rising from the bottom edge, over
/// a map left as it is.
///
/// Not a sheet. A sheet is a route, and a step behind one would put the header
/// behind it too — back has to stay live and tappable while a driver is naming
/// their track, because that is exactly when they remember the split they put
/// in the wrong place. Nothing is dimmed behind it either: the lines they just
/// placed are what they are naming, and a scrim over them buys nothing that
/// the panel's own edge does not already say.
class TrackEditorPanel extends StatelessWidget {
  const TrackEditorPanel({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    // The panel lifts itself over the keyboard, because the screen underneath
    // does not resize for it: a map that re-frames on every frame of the
    // keyboard's slide re-projects its whole tile grid a hundred times to say
    // the same thing, and step 4 is where a driver first opens one.
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Align(
      alignment: AlignmentDirectional.bottomCenter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
          border: Border(top: BorderSide(color: palette.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.md,
              AppSpacing.gutter,
              AppSpacing.xl + keyboard,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.hairline,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadii.xs),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Step 4 — what the thing is called, what drives it, and the save.
///
/// The last step. There was a review panel after this one, listing back the
/// lines the driver had just placed on the map they were still looking at, and
/// a save behind a second button. Naming the track is the last thing left to
/// decide, so it is the last thing asked, and the button under it finishes.
///
/// The name is mandatory and the dead button is the whole message: a helper
/// line under an empty field says the same thing twice, and the driver has
/// already read the step's title.
class TrackEditorDetailsStep extends StatelessWidget {
  const TrackEditorDetailsStep({
    required this.editor,
    required this.nameController,
    required this.layoutNameController,
    required this.onNameChanged,
    required this.onLayoutNameChanged,
    required this.onTypeToggled,
    required this.onSave,
    super.key,
  });

  final TrackEditorState editor;
  final TextEditingController nameController;
  final TextEditingController layoutNameController;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onLayoutNameChanged;
  final ValueChanged<TrackType> onTypeToggled;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return TrackEditorPanel(
      children: <Widget>[
        if (editor.target.needsTrackName) ...<Widget>[
          RlTextField(
            label: strings.trackEditorNameLabel,
            hint: strings.trackEditorNameHint,
            controller: nameController,
            textInputAction: TextInputAction.done,
            onChanged: onNameChanged,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            strings.trackEditorVehicleLabel.toUpperCase(),
            style: context.typography.labelSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            container: true,
            label: strings.trackEditorVehicleLabel,
            child: Row(
              children: <Widget>[
                for (final TrackType type in authorableTrackTypes) ...<Widget>[
                  // Two halves of the panel's width, close enough together to
                  // read as one control. Content-sized pills left a lake of
                  // surface between them and looked like two unrelated tags.
                  if (type != authorableTrackTypes.first)
                    const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: RlChip(
                      label: type.label(strings),
                      icon: type.icon,
                      selected: editor.types.contains(type),
                      onTap: () => onTypeToggled(type),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (editor.target.needsLayoutName) ...<Widget>[
          RlTextField(
            label: strings.trackEditorLayoutLabel,
            hint: strings.trackEditorLayoutHint,
            controller: layoutNameController,
            textInputAction: TextInputAction.done,
            onChanged: onLayoutNameChanged,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        // The one thing a driver cannot work out from the map behind this
        // panel: the outline is missing on purpose, and arrives on its own.
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surfaceRaised,
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
            border: Border.all(color: palette.hairline),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: palette.inkFaint,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    strings.trackEditorOutlineNote,
                    style: context.typography.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (editor.failure != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlNotice(
            message: editor.createdTrackId == null
                ? strings.trackEditorSaveFailed
                : strings.trackEditorTrackSavedNoLayout,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        RlButton(
          label: editor.target.needsTrackName
              ? strings.trackEditorSaveTrack
              : strings.trackEditorSaveLayout,
          isBusy: editor.isSaving,
          onPressed: editor.canSave ? onSave : null,
        ),
      ],
    );
  }
}
