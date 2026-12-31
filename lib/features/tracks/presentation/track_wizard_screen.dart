import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../application/track_wizard_controller.dart';
import 'widgets/wizard_map.dart';
import 'widgets/wizard_steps.dart';

/// Making a track, or another layout on one, in five steps: basics, an
/// outline, the start line, splits, and a look over it.
///
/// Not one-way: Back walks the steps in reverse and nothing a step placed is
/// lost by leaving it. Pops with the track id once saved.
class TrackWizardScreen extends ConsumerStatefulWidget {
  const TrackWizardScreen({required this.target, super.key});

  static Route<String?> route(TrackWizardTarget target) =>
      MaterialPageRoute<String?>(
        settings: const RouteSettings(name: 'track_wizard'),
        builder: (_) => TrackWizardScreen(target: target),
      );

  final TrackWizardTarget target;

  @override
  ConsumerState<TrackWizardScreen> createState() => _TrackWizardScreenState();
}

class _TrackWizardScreenState extends ConsumerState<TrackWizardScreen> {
  // Owned here so a rebuild on every keystroke does not reset the cursor.
  late final TextEditingController _trackName;
  late final TextEditingController _layoutName;

  TrackWizardController get _controller =>
      ref.read(trackWizardProvider(widget.target).notifier);

  @override
  void initState() {
    super.initState();
    final TrackWizardState state = ref.read(trackWizardProvider(widget.target));
    _trackName = TextEditingController(text: state.trackName);
    _layoutName = TextEditingController(text: state.layoutName);
  }

  @override
  void dispose() {
    _trackName.dispose();
    _layoutName.dispose();
    super.dispose();
  }

  Future<void> _back() async {
    final TrackWizardStep? previous = _controller.previous;
    if (previous != null) {
      _controller.goTo(previous);
      return;
    }
    await _close();
  }

  Future<void> _close() async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final TrackWizardState state = ref.read(trackWizardProvider(widget.target));
    final bool untouched =
        state.trackName.isEmpty &&
        state.layoutName.isEmpty &&
        state.outline == null &&
        state.taps.isEmpty;
    if (untouched) {
      navigator.pop();
      return;
    }
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.trackEditorDiscardTitle,
      message: strings.trackEditorDiscardBody,
      confirmLabel: strings.trackEditorDiscardConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed == true) navigator.pop();
  }

  Future<void> _primary() async {
    final TrackWizardState state = ref.read(trackWizardProvider(widget.target));
    if (state.step != TrackWizardStep.review) {
      FocusScope.of(context).unfocus();
      _controller.advance();
      return;
    }
    final NavigatorState navigator = Navigator.of(context);
    final String? trackId = await _controller.save();
    if (trackId != null) navigator.pop(trackId);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final TrackWizardState state = ref.watch(
      trackWizardProvider(widget.target),
    );
    ref.watch(wizardFrameProvider(widget.target));
    // Seeded asynchronously for a new layout: the track's name arrives after
    // the first frame, and the field must not stay blank.
    if (_trackName.text.isEmpty && state.trackName.isNotEmpty) {
      _trackName.text = state.trackName;
    }

    final ({String title, String subtitle}) heading = wizardHeading(
      state,
      strings,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _back();
      },
      child: RlScaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _WizardHeader(step: state.step, onClose: _close),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.lg,
                    AppSpacing.page,
                    AppSpacing.xl,
                  ),
                  children: <Widget>[
                    _Heading(title: heading.title, subtitle: heading.subtitle),
                    const SizedBox(height: AppSpacing.xl),
                    WizardStepBody(
                      state: state,
                      controller: _controller,
                      trackName: _trackName,
                      layoutName: _layoutName,
                    ),
                    if (state.failure != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.lg),
                      RlNotice(message: state.failure!.describe(strings)),
                    ],
                  ],
                ),
              ),
              WizardFooter(
                onBack: state.step == TrackWizardStep.basics ? null : _back,
                primaryLabel: _primaryLabel(state, strings),
                onPrimary: state.canAdvance ? _primary : null,
                isBusy: state.isSaving,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _primaryLabel(TrackWizardState state, AppStrings strings) =>
      switch (state.step) {
        TrackWizardStep.drive => strings.wizardDriveStop,
        TrackWizardStep.review =>
          state.target.asksForTrack
              ? strings.wizardSaveTrack
              : strings.wizardSaveLayout,
        _ => strings.wizardNext,
      };
}

/// One step of the wizard on its own, opened from the edit screen: change the
/// outline, the start line or the splits, then come back.
class TrackWizardStepScreen extends ConsumerStatefulWidget {
  const TrackWizardStepScreen({
    required this.target,
    required this.step,
    super.key,
  });

  static Route<void> route(TrackWizardTarget target, TrackWizardStep step) =>
      MaterialPageRoute<void>(
        settings: RouteSettings(name: 'track_wizard_${step.name}'),
        builder: (_) => TrackWizardStepScreen(target: target, step: step),
      );

  final TrackWizardTarget target;

  /// [TrackWizardStep.basics] (a track's own name and vehicle),
  /// [TrackWizardStep.outline], [TrackWizardStep.start] or
  /// [TrackWizardStep.sectors].
  final TrackWizardStep step;

  @override
  ConsumerState<TrackWizardStepScreen> createState() =>
      _TrackWizardStepScreenState();
}

class _TrackWizardStepScreenState extends ConsumerState<TrackWizardStepScreen> {
  // Only the track-name edit has a text field here; owned so a keystroke does
  // not rebuild the field from state and lose the cursor.
  final TextEditingController _trackName = TextEditingController();

  TrackWizardController get _controller =>
      ref.read(trackWizardProvider(widget.target).notifier);

  @override
  void dispose() {
    _trackName.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.goTo(widget.step);
    });
  }

  bool get _tracing => widget.step == TrackWizardStep.outline;

  void _back() {
    final TrackWizardState state = ref.read(trackWizardProvider(widget.target));
    if (_tracing &&
        (state.step == TrackWizardStep.drive ||
            state.step == TrackWizardStep.draw)) {
      _controller.goTo(TrackWizardStep.outline);
      return;
    }
    _controller.stopTracing();
    Navigator.of(context).pop();
  }

  Future<void> _save() async {
    final NavigatorState navigator = Navigator.of(context);
    final String? trackId = await _controller.save();
    if (trackId != null) navigator.pop();
  }

  void _primary() {
    if (widget.step == TrackWizardStep.basics) {
      _save();
      return;
    }
    final TrackWizardState state = ref.read(trackWizardProvider(widget.target));
    if (_tracing && state.step != TrackWizardStep.start) {
      _controller.advance();
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final TrackWizardState state = ref.watch(
      trackWizardProvider(widget.target),
    );
    ref.watch(wizardFrameProvider(widget.target));

    // A finished trace moves the controller on to the start line; here that
    // means this screen's job is done.
    ref.listen<TrackWizardStep>(
      trackWizardProvider(widget.target).select((TrackWizardState s) => s.step),
      (TrackWizardStep? previous, TrackWizardStep next) {
        if (_tracing &&
            next == TrackWizardStep.start &&
            (previous == TrackWizardStep.drive ||
                previous == TrackWizardStep.draw)) {
          Navigator.of(context).pop();
        }
      },
    );

    final ({String title, String subtitle}) heading = wizardHeading(
      state,
      strings,
    );
    // The catalog is read after the first frame; the field was built empty.
    if (_trackName.text.isEmpty && state.trackName.isNotEmpty) {
      _trackName.text = state.trackName;
    }
    final String label = switch (state.step) {
      TrackWizardStep.basics => strings.actionSave,
      TrackWizardStep.drive => strings.wizardDriveStop,
      TrackWizardStep.outline || TrackWizardStep.draw => strings.wizardNext,
      _ => strings.actionDone,
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _back();
      },
      child: RlScaffold(
        appBar: RlAppBar(
          title: heading.title,
          showBackButton: true,
          onBack: _back,
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.lg + AppSpacing.xxs,
                    AppSpacing.page,
                    AppSpacing.xl,
                  ),
                  children: <Widget>[
                    Text(
                      heading.subtitle,
                      style: context.typography.bodyMedium?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (state.step == widget.step || _tracing)
                      WizardStepBody(
                        state: state,
                        controller: _controller,
                        trackName: _trackName,
                      ),
                    if (state.failure != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.lg),
                      RlNotice(message: state.failure!.describe(strings)),
                    ],
                  ],
                ),
              ),
              WizardFooter(
                primaryLabel: label,
                onPrimary:
                    (widget.step == TrackWizardStep.basics
                        ? state.canSave
                        : state.canAdvance)
                    ? _primary
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WizardHeader extends StatelessWidget {
  const _WizardHeader({required this.step, required this.onClose});

  final TrackWizardStep step;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.page,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              RlIconButton(
                icon: RlGlyph(RlGlyphs.close, color: palette.ink),
                semanticLabel: strings.actionClose,
                onPressed: onClose,
              ),
              const Spacer(),
              Text(
                strings.wizardStepOf(step.number, TrackWizardStep.count),
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.sm),
            child: _Progress(fraction: step.number / TrackWizardStep.count),
          ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      child: SizedBox(
        height: 3,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            ColoredBox(color: palette.hairline),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fraction,
              child: ColoredBox(color: palette.accent),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: context.typography.headlineLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          subtitle,
          style: context.typography.bodyLarge?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

/// Back and the step's own button, pinned to the bottom.
class WizardFooter extends StatelessWidget {
  const WizardFooter({
    required this.primaryLabel,
    required this.onPrimary,
    this.onBack,
    this.isBusy = false,
    super.key,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onBack;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final VoidCallback? back = onBack;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        AppSpacing.lg,
      ),
      child: Row(
        children: <Widget>[
          if (back != null) ...<Widget>[
            RlButton(
              label: strings.wizardBack,
              variant: RlButtonVariant.secondary,
              expand: false,
              onPressed: back,
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: RlButton(
              label: primaryLabel,
              isBusy: isBusy,
              onPressed: onPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
