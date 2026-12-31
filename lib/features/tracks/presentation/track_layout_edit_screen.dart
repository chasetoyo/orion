import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_text_field.dart';
import '../../settings/application/units_controller.dart';
import '../application/track_removal_controller.dart';
import '../application/track_wizard_controller.dart';
import 'track_wizard_screen.dart';
import 'widgets/wizard_map.dart';
import 'widgets/wizard_steps.dart';

/// Changing a layout nobody has timed on yet — or a copy of one that has.
///
/// One row per thing a layout is: its name, its outline, its start line and
/// its splits. Each opens the wizard step that made it, and Done saves the
/// lot in one request. A copy is saved as a new layout beside the original,
/// which keeps every lap timed on it.
class TrackLayoutEditScreen extends ConsumerWidget {
  const TrackLayoutEditScreen({required this.target, super.key});

  static Route<void> route(TrackWizardTarget target) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'track_layout_edit'),
    builder: (_) => TrackLayoutEditScreen(target: target),
  );

  /// An [EditLayoutWizard] or a [CopyLayoutWizard].
  final TrackWizardTarget target;

  bool get _isCopy => target is CopyLayoutWizard;

  Future<void> _save(BuildContext context, WidgetRef ref) async {
    final NavigatorState navigator = Navigator.of(context);
    final String? trackId = await ref
        .read(trackWizardProvider(target).notifier)
        .save();
    if (trackId != null) navigator.pop();
  }

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final TrackWizardState state = ref.read(trackWizardProvider(target));
    final String? name = await showRlSheet<String>(
      context: context,
      builder: (_) => _NameSheet(initial: state.layoutName),
    );
    if (name != null) {
      ref.read(trackWizardProvider(target).notifier).setLayoutName(name);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final TrackWizardState state = ref.read(trackWizardProvider(target));
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.layoutDeleteTitle,
      message: strings.layoutDeleteBody(state.layoutName, state.trackName),
      confirmLabel: strings.layoutDelete,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;
    final EditLayoutWizard edit = target as EditLayoutWizard;
    final bool removed = await ref
        .read(trackRemovalControllerProvider.notifier)
        .removeConfig(edit.trackId, edit.configId);
    if (removed) navigator.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final TrackWizardState state = ref.watch(trackWizardProvider(target));
    ref.watch(wizardFrameProvider(target));
    final AppFailure? removal = ref.watch(trackRemovalControllerProvider);
    final double? lap = state.lapLength;
    final bool hasOutline = state.outline != null;

    String? outlineValue() {
      if (!hasOutline) return strings.layoutOutlineNone;
      final String length = Distance.fromMetres(
        state.outline!.length,
      ).lengthLabel(units, strings);
      return state.outlineMethod == OutlineMethod.drawn
          ? strings.layoutOutlineDrawn(length)
          : strings.layoutOutlineDriven(length);
    }

    void open(TrackWizardStep step) =>
        Navigator.of(context).push(TrackWizardStepScreen.route(target, step));

    return RlScaffold(
      // The name sheet raises a keyboard over this page; resizing for it would
      // re-frame the map behind the sheet on every frame of the slide.
      resizeToAvoidBottomInset: false,
      appBar: RlAppBar(
        title: _isCopy ? strings.layoutCopyTitle : strings.layoutEditTitle,
        showBackButton: true,
        actions: <Widget>[
          RlAppBarTextAction(
            label: strings.actionDone,
            onPressed: state.canSave ? () => _save(context, ref) : null,
          ),
        ],
      ),
      // Fills the screen exactly, the map taking whatever the rows leave, and
      // scrolls only when the rows and the smallest useful map do not fit.
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: <Widget>[
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.lg + AppSpacing.xxs,
                  AppSpacing.page,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (hasOutline) ...<Widget>[
                      Expanded(
                        child: IgnorePointer(
                          child: FramedWizardMap(
                            state: state.copyWith(step: TrackWizardStep.review),
                            // A minimum: Expanded stretches it past this.
                            height: 200,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    RlGroup(
                      children: <Widget>[
                        RlListRow(
                          label: strings.layoutEditName,
                          value: state.layoutName,
                          onTap: () => _rename(context, ref),
                        ),
                        RlListRow(
                          label: strings.layoutEditOutline,
                          value: outlineValue(),
                          onTap: () => open(TrackWizardStep.outline),
                        ),
                        RlListRow(
                          label: strings.layoutEditStart,
                          value: hasOutline
                              ? directionLabel(state, strings) ??
                                    (lap == null
                                        ? '—'
                                        : Distance.fromMetres(
                                            lap,
                                          ).lengthLabel(units, strings))
                              : strings.layoutEditNeedsOutline,
                          onTap: hasOutline
                              ? () => open(TrackWizardStep.start)
                              : null,
                        ),
                        RlListRow(
                          label: strings.layoutEditSectors,
                          value: hasOutline ? '${state.sectorCount}' : '—',
                          onTap: hasOutline && state.start != null
                              ? () => open(TrackWizardStep.sectors)
                              : null,
                        ),
                      ],
                    ),
                    if (state.failure != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.lg),
                      RlNotice(message: state.failure!.describe(strings)),
                    ],
                    if (!_isCopy) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      if (!hasOutline) const Spacer(),
                      if (removal != null) ...<Widget>[
                        RlNotice(message: removal.describe(strings)),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      RlGroup(
                        children: <Widget>[
                          RlListRow(
                            label: strings.layoutDelete,
                            glyph: RlGlyphs.trash,
                            tone: palette.destructive,
                            showChevron: false,
                            onTap: () => _delete(context, ref),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.initial});

  final String initial;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final String name = _name.text.trim();
    Navigator.of(context).pop(name.isEmpty ? null : name);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return RlSheet(
      title: strings.wizardLayoutName,
      children: <Widget>[
        RlTextField(
          label: strings.wizardLayoutName,
          controller: _name,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _done(),
        ),
        const SizedBox(height: AppSpacing.lg),
        RlButton(label: strings.actionSave, onPressed: _done),
      ],
    );
  }
}
