import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/result/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/import_result.dart';
import '../../../../services/files/document_picker.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../../widgets/rl_text_field.dart';
import '../../application/session_import_controller.dart';

/// Imports a session from a file. Returns its id, or null when the driver
/// backed out.
///
/// [shared] is a file another app handed over, checked straight away. When the
/// sheet is already open it takes the file itself, and this returns null.
Future<String?> showSessionImportSheet(
  BuildContext context, {
  Result<PickedDocument?>? shared,
}) async {
  final _SessionImportSheetState? open = _openSheet;
  if (open != null && shared != null) {
    open._receive(shared);
    return null;
  }
  return showRlSheet<String>(
    context: context,
    builder: (BuildContext _) => _SessionImportSheet(shared: shared),
  );
}

_SessionImportSheetState? _openSheet;

class _SessionImportSheet extends ConsumerStatefulWidget {
  const _SessionImportSheet({this.shared});

  final Result<PickedDocument?>? shared;

  @override
  ConsumerState<_SessionImportSheet> createState() =>
      _SessionImportSheetState();
}

class _SessionImportSheetState extends ConsumerState<_SessionImportSheet> {
  /// Names the track or layout the import creates.
  final TextEditingController _name = TextEditingController();

  SessionImportController get _controller =>
      ref.read(sessionImportControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _openSheet = this;
    final Result<PickedDocument?>? shared = widget.shared;
    if (shared == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _receive(shared);
    });
  }

  @override
  void dispose() {
    _leave();
    _name.dispose();
    super.dispose();
  }

  /// A sheet on its way out can't take a file: it would close with it.
  void _leave() {
    if (_openSheet == this) _openSheet = null;
  }

  void _receive(Result<PickedDocument?> shared) {
    _name.clear();
    unawaited(_controller.open(shared));
  }

  Future<void> _choose() async {
    _name.clear();
    await _controller.choose();
  }

  Future<void> _import() async {
    final NavigatorState navigator = Navigator.of(context);
    final String? id = await _controller.import(name: _name.text);
    if (id == null || !mounted) return;
    _leave();
    navigator.pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SessionImportState state = ref.watch(sessionImportControllerProvider);
    final ImportResult? preview = state.preview;
    final AppFailure? failure = state.failure;

    return RlSheet(
      title: strings.sessionsImportTitle,
      message: state.fileName ?? strings.sessionsImportBody,
      actions: <Widget>[
        if (preview != null)
          RlButton(
            label: preview.alreadyImported
                ? strings.sessionsImportOpen
                : strings.sessionsImportConfirm,
            isBusy: state.step == SessionImportStep.importing,
            onPressed: _import,
          )
        else if (failure != null && _controller.canRetry)
          RlButton(label: strings.actionTryAgain, onPressed: _controller.check)
        else
          RlButton(
            label: strings.sessionsImportChoose,
            isBusy: state.step == SessionImportStep.checking,
            onPressed: _choose,
          ),
        if (preview != null ||
            (failure != null && _controller.canRetry)) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          RlButton(
            label: strings.sessionsImportChooseAnother,
            variant: RlButtonVariant.quiet,
            onPressed: state.isBusy ? null : _choose,
          ),
        ],
      ],
      children: <Widget>[
        if (preview != null)
          _Preview(preview: preview, name: _name, enabled: !state.isBusy),
        if (failure != null) ...<Widget>[
          if (preview != null) const SizedBox(height: AppSpacing.md),
          RlNotice(message: failure.describe(strings)),
        ],
      ],
    );
  }
}

/// What the file holds and where it will be filed.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.preview,
    required this.name,
    required this.enabled,
  });

  final ImportResult preview;
  final TextEditingController name;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final ImportTrackResolution track = preview.track;
    final ImportRecordingSummary? recording = preview.recording;
    final DateTime? startedAt = recording?.startedAt?.toLocal();
    final double? durationS = recording?.durationS;
    final String locale = Localizations.localeOf(context).toString();
    final bool isNew = !preview.alreadyImported;

    final String? notice = !isNew
        ? strings.sessionsImportAlready
        : switch (track.outcome) {
            ImportOutcome.none => strings.sessionsImportNoLaps,
            _ => null,
          };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Not an RlGroup: its fill reads as a dark box on the dark sheet.
        RlSheetMenu(
          children: <Widget>[
            RlListRow(
              label: strings.sessionsImportTrack,
              value: switch (track.outcome) {
                ImportOutcome.newTrack => strings.sessionsImportTrackNew,
                ImportOutcome.none => strings.sessionsImportTrackNone,
                _ => track.trackName ?? strings.sessionsUnknownTrack,
              },
              readOnly: true,
              showChevron: false,
            ),
            if (track.outcome == ImportOutcome.matched)
              if (track.trackConfigName case final String layout)
                RlListRow(
                  label: strings.sessionsImportLayout,
                  value: layout,
                  readOnly: true,
                  showChevron: false,
                ),
            if (startedAt != null)
              RlListRow(
                label: strings.sessionsImportDate,
                value: recording!.hasDate
                    ? DateFormatting.sessionDate(startedAt, locale)
                    : strings.sessionsImportDateMissing,
                readOnly: true,
                showChevron: false,
              ),
            if (durationS != null)
              RlListRow(
                label: strings.freeDriveDuration,
                value: strings.sessionsImportMinutes((durationS / 60).ceil()),
                readOnly: true,
                showChevron: false,
              ),
          ],
        ),
        if (notice != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlNotice(message: notice, tone: RlNoticeTone.info),
        ],
        if (isNew && track.outcome.createsTrack) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlTextField(
            label: track.outcome == ImportOutcome.newTrack
                ? strings.sessionsImportTrackName
                : strings.sessionsImportLayoutName,
            controller: name,
            enabled: enabled,
            textInputAction: TextInputAction.done,
          ),
        ],
      ],
    );
  }
}
