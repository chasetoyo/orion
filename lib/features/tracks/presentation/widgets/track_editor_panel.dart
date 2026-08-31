import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_track.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_chip.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_text_field.dart';
import '../../application/layout_draft.dart';
import '../../application/track_editor_controller.dart';
import '../../application/track_filters.dart';
import 'track_editor_marks.dart';

/// The frame the last two steps sit in: a scrim over the map, and a panel
/// rising from the bottom edge.
///
/// Not a sheet. A sheet is a route, and a step behind one would put the
/// header behind it too — back has to stay live and tappable while a driver
/// is naming their track, because that is exactly when they remember the
/// split they put in the wrong place.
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

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Dims the map without hiding it: the lines a driver just placed are
        // what they are about to name and confirm.
        IgnorePointer(
          child: ColoredBox(color: palette.canvas.withValues(alpha: 0.8)),
        ),
        Align(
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
        ),
      ],
    );
  }
}

/// Step 4 — what the thing is called, and what drives it.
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
    required this.onNext,
    super.key,
  });

  final TrackEditorState editor;
  final TextEditingController nameController;
  final TextEditingController layoutNameController;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onLayoutNameChanged;
  final ValueChanged<TrackType> onTypeToggled;
  final VoidCallback onNext;

  /// Car or kart, and both is an answer. A karting circuit inside a road
  /// course is one venue driven two ways, and a control that made the driver
  /// pick one filed their track under half of what it is.
  ///
  /// RC is a real track type in the catalog and a real filter, but nobody
  /// places a start line on a phone standing beside an RC circuit, and a third
  /// option here is a third thing to read at a track day.
  static const List<TrackType> _vehicleTypes = <TrackType>[
    TrackType.car,
    TrackType.kart,
  ];

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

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
                for (final TrackType type in _vehicleTypes) ...<Widget>[
                  if (type != _vehicleTypes.first)
                    const SizedBox(width: AppSpacing.sm),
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
        RlButton(
          label: strings.trackEditorReviewAction,
          onPressed: editor.canAdvance ? onNext : null,
        ),
      ],
    );
  }
}

/// Step 5 — everything the four steps before it produced, and the save.
class TrackEditorReviewStep extends StatelessWidget {
  const TrackEditorReviewStep({
    required this.editor,
    required this.onSave,
    super.key,
  });

  final TrackEditorState editor;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final LayoutDraft draft = editor.draft;

    return TrackEditorPanel(
      children: <Widget>[
        RlListRow(
          icon: stepIcon(TrackEditorStep.start),
          label: strings.trackEditorMarkStart,
          value: draft.startLine == null
              ? strings.trackEditorNotPlaced
              : strings.trackEditorPlaced,
        ),
        RlListRow(
          icon: stepIcon(TrackEditorStep.finish),
          label: strings.trackEditorMarkFinish,
          value: draft.finishLine == null
              ? strings.trackEditorSameAsStart
              : strings.trackEditorPlaced,
        ),
        RlListRow(
          icon: stepIcon(TrackEditorStep.sectors),
          label: strings.trackEditorToolSectors,
          value: strings.trackEditorSectorCount(draft.splitLines.length),
        ),
        const SizedBox(height: AppSpacing.md),
        // The one thing a driver cannot work out from the map in front of
        // them: the outline is missing on purpose, and arrives on its own.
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
