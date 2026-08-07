import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_track.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_chip.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_text_field.dart';
import '../application/track_editor_controller.dart';
import '../application/track_editor_target.dart';

/// Naming what the map step drew, and saving it.
///
/// Split from the editor so the map keeps the whole screen: a name field and a
/// keyboard over a map is how you end up placing a mark you cannot see.
class TrackEditorDetailsScreen extends ConsumerStatefulWidget {
  const TrackEditorDetailsScreen({required this.target, super.key});

  static Route<String?> route(TrackEditorTarget target) =>
      MaterialPageRoute<String?>(
        builder: (_) => TrackEditorDetailsScreen(target: target),
      );

  final TrackEditorTarget target;

  @override
  ConsumerState<TrackEditorDetailsScreen> createState() =>
      _TrackEditorDetailsScreenState();
}

class _TrackEditorDetailsScreenState
    extends ConsumerState<TrackEditorDetailsScreen> {
  // Owned here rather than rebuilt from state each frame: a field fed a fresh
  // controller on every keystroke loses the cursor to the end of the line,
  // which is unusable for correcting a typo mid-word.
  late final TextEditingController _name;
  late final TextEditingController _layoutName;

  @override
  void initState() {
    super.initState();
    final TrackEditorState state = ref.read(
      trackEditorControllerProvider(widget.target),
    );
    _name = TextEditingController(text: state.name);
    _layoutName = TextEditingController(text: state.layoutName);
  }

  @override
  void dispose() {
    _name.dispose();
    _layoutName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final NavigatorState navigator = Navigator.of(context);
    final String? trackId = await ref
        .read(trackEditorControllerProvider(widget.target).notifier)
        .save();
    if (trackId == null) return; // Reported inline by the notice.

    // Only this route. The map step underneath is watching for a result and
    // pops itself when it gets one — popping it from here too was a third pop
    // for two routes, and the one it took was the screen that opened the
    // editor, leaving the driver on a track with nothing to go back to.
    navigator.pop(trackId);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final TrackEditorTarget target = widget.target;
    final TrackEditorState state = ref.watch(
      trackEditorControllerProvider(target),
    );
    final TrackEditorController controller = ref.read(
      trackEditorControllerProvider(target).notifier,
    );

    return RlScaffold(
      appBar: RlAppBar(title: _title(strings), showBackButton: true),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: <Widget>[
          if (target.needsTrackName) ...<Widget>[
            RlTextField(
              label: strings.trackEditorNameLabel,
              hint: strings.trackEditorNameHint,
              controller: _name,
              onChanged: controller.setName,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              strings.trackEditorTypesLabel,
              style: context.typography.labelMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: <Widget>[
                for (final TrackType type in TrackType.values)
                  RlChip(
                    label: _typeLabel(strings, type),
                    selected: state.types.contains(type),
                    onTap: () => controller.setTypes(_toggled(state, type)),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (target.needsLayoutName)
            RlTextField(
              label: strings.trackEditorLayoutLabel,
              hint: strings.trackEditorLayoutHint,
              controller: _layoutName,
              onChanged: controller.setLayoutName,
            ),
        ],
      ),
      bottomBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (state.failure != null) ...<Widget>[
                RlNotice(
                  message: state.createdTrackId == null
                      ? strings.trackEditorSaveFailed
                      : strings.trackEditorTrackSavedNoLayout,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              RlButton(
                label: strings.trackEditorSave,
                isBusy: state.isSaving,
                onPressed: state.canSave ? _save : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A track keeps at least one type; clearing the last one would leave a
  /// venue that matches no filter at all.
  List<TrackType> _toggled(TrackEditorState state, TrackType type) {
    if (!state.types.contains(type)) {
      return <TrackType>[...state.types, type];
    }
    if (state.types.length == 1) return state.types;
    return <TrackType>[
      for (final TrackType existing in state.types)
        if (existing != type) existing,
    ];
  }

  String _title(AppStrings strings) => switch (widget.target) {
    NewTrack() => strings.trackEditorDetailsTitle,
    NewConfig() => strings.trackEditorLayoutDetailsTitle,
    EditTrack() => strings.trackEditTrackTitle,
    EditConfig() => strings.trackEditLayoutTitle,
  };

  static String _typeLabel(AppStrings strings, TrackType type) =>
      switch (type) {
        TrackType.car => strings.trackTypeCar,
        TrackType.kart => strings.trackTypeKart,
        TrackType.rc => strings.trackTypeRc,
      };
}
