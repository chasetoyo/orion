import 'package:material_ui/material_ui.dart';

import '../../../core/result/result.dart';
import '../../../services/files/document_picker.dart';
import 'session_summary_screen.dart';
import 'widgets/session_import_sheet.dart';

/// Imports a session, then opens it. [shared] is a file another app handed
/// over; without one the driver picks a file from the sheet.
Future<void> importSession(
  BuildContext context, {
  Result<PickedDocument?>? shared,
}) async {
  final NavigatorState navigator = Navigator.of(context);
  final String? id = await showSessionImportSheet(context, shared: shared);
  if (id == null || !navigator.mounted) return;
  await navigator.push(SessionSummaryScreen.route(id));
}
