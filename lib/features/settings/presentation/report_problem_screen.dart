import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/problem_reports_api.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_text_field.dart';
import '../application/report_problem_controller.dart';

/// A note about what went wrong, sent with the app's log.
class ReportProblemScreen extends ConsumerStatefulWidget {
  const ReportProblemScreen({this.note = '', super.key});

  /// [note] starts the message off, for a report about something in particular.
  static Route<void> route({String note = ''}) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'report_problem'),
    builder: (_) => ReportProblemScreen(note: note),
  );

  final String note;

  @override
  ConsumerState<ReportProblemScreen> createState() =>
      _ReportProblemScreenState();
}

class _ReportProblemScreenState extends ConsumerState<ReportProblemScreen> {
  late final TextEditingController _note = TextEditingController(
    text: widget.note,
  );
  String? _noteError;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _clearErrors() {
    ref.read(reportProblemControllerProvider.notifier).clearFailure();
    if (_noteError != null) setState(() => _noteError = null);
  }

  Future<void> _send() async {
    if (_note.text.trim().isEmpty) {
      setState(() => _noteError = context.strings.reportProblemNoteRequired);
      return;
    }
    FocusScope.of(context).unfocus();
    await ref.read(reportProblemControllerProvider.notifier).send(_note.text);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final ReportProblemState state = ref.watch(reportProblemControllerProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.reportProblemTitle, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.page,
            vertical: AppSpacing.lg,
          ),
          children: state.sent
              ? <Widget>[
                  RlNotice(
                    message: strings.reportProblemSent,
                    tone: RlNoticeTone.success,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  RlButton(
                    label: strings.actionDone,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ]
              : <Widget>[
                  RlTextField(
                    label: strings.reportProblemNoteLabel,
                    controller: _note,
                    hint: strings.reportProblemNoteHint,
                    errorText: _noteError,
                    lines: 6,
                    maxLength: ProblemReport.maxMessageLength,
                    enabled: !state.isSending,
                    onChanged: (_) => _clearErrors(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    strings.reportProblemLogDetail,
                    style: context.typography.bodySmall?.copyWith(
                      color: context.palette.inkMuted,
                    ),
                  ),
                  if (state.failure != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xl),
                    RlNotice(message: state.failure!.describe(strings)),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  RlButton(
                    label: strings.reportProblemSend,
                    isBusy: state.isSending,
                    onPressed: _send,
                  ),
                ],
        ),
      ),
    );
  }
}
